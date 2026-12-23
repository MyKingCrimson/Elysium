--!strict
-- Purpose: how the Stooper moves: feeding on its three sleepers, letting them go, walking, its two arm attacks. Maths only.
-- Dependencies: MotionMath, StooperFalls (how a sleeper goes down), StooperArms (how a gripping arm becomes a weapon).
-- Public: StooperMotion.new(parts) -> state; StooperMotion.update(state, dt, input) -> pose, sleepers; StooperMotion.Moves, ReleaseSeconds; lay(sleeper, name, free, breath).
--
-- parts: name -> { parent, pivot, centre, hinge? }, in studs from the middle sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's Transform. sleepers: Middle, Right, Left -> R15 joint -> degrees; hips, a CFrame about
-- the hip joint in the axes of its root (R is not in it); shrugR and shrugL, studs a shoulder rises;
-- chest, studs the chest alone comes out (its own axes; head and arms stay). state.pearl (0 to 1) at state.pearlAt is the light that runs up out of the sleeper;
-- state.dark and state.fade: how far it is gone into the dark.
-- What stays where it is, whatever the body does: feet on the floor, the head on the head it holds, a pad on the brow of each other one.
-- Letting go is one line of time for each sleeper (CFG.Go), laid down first and only then left; backward, it takes the sleeper up again.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local ARMED = require(script.Parent:WaitForChild("StooperArms")) :: any
local FALLS = require(script.Parent:WaitForChild("StooperFalls")) :: any

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, hinge: Vector3? }
export type Input = {
	mode: string?, -- "still" (feeding, nil too) | "fighting" (the outer two are laid down) | "walking" (it holds nobody) | "letting_go" (all, and it leaves)
	keep: { [string]: boolean }?, -- while fighting: Left or Right that it still holds, while the other arm fights
	loose: boolean?, -- while fighting: its posture broke, it lays the middle one down too
	look: Vector3?, -- the nearest player's head, in the axes of the root
	walk: Vector3?, -- studs a second the root moves, in its own axes
	turn: number?, -- radians a second it turns about Y
	lying: { Vector3 }?, -- where bodies lie (their hips, chest, head, elbows and knees), in the axes of the root: its feet go high over them and never down on them
	move: string?, frame: number?, -- a name in Moves and its frame, 60 a second, while an attack plays
	aim: number?, -- radians about Y from straight ahead (left is more) to whom it strikes; Grab picks the arm on that side, Reap is the sickle's (left), Sweep the lash's (right)
}

local StooperMotion = {}

local CFG = {
	Breath = 6.4, -- seconds a breath; slower than the Keeper, it is twice as tall
	SleeperBreath = 4.6,
	Chest = { Middle = Vector3.new(0, 0, -0.17), Right = Vector3.new(0.17, 0, 0), Left = Vector3.new(0, 0, -0.17) }, -- studs the chest of each comes up with a breath as it lies, in its own axes: to the front on their backs, to its upper side for the other
	Meal = { 3.4, 5 }, -- seconds from one swallow to the next, never even
	Second = 0.55, -- a smaller jerk straight after the first, this share of it
	Again = 0.36, -- seconds between the two
	JoltRise = 0.07, JoltFall = 0.27, -- together under half a second
	Knee = 0.14, -- studs the hips sink on the side whose knee gives way
	Shrug = 0.34, -- studs the shoulders snap up
	Twist = 26, Arch = 3, -- degrees its chest turns and leans back with it
	Tremble = 18, TrembleRate = 6.5, -- degrees and times a second forearms and hands shake after it, to be seen from 20 studs; gone within TrembleTime
	TrembleTime = 1.7,
	Draw = 0.75, -- seconds before the jolt that the folds begin to tighten
	RowStep = 0.27, -- seconds the mouthful takes from one row of the neck to the next
	RowWide = 0.5, -- and how long before and after its middle a row feels it
	Swell = { 0.1, 0.75, 1.15, 1.15, 1.1, 0.34, 0.34, 0.34 }, -- studs the skin comes out, row by row (the skin of the neck follows 0.7 of it): one lump, almost twice as wide as the neck.
	-- The first row lies against the folds of the head and has no room
	Knead = 0.11, -- studs the folds go in and out, one ring after the other
	KneadTime = 2.1, -- seconds a wave
	Squeeze = 0.17, -- studs further in as it draws
	Plate = 1.2, PlateSwallow = 4, PlateFull = 1.6, -- degrees the plates stand open: always, as a mouthful goes under them, and just after
	PlateWalk = 2.4, -- and as it walks: a wave from the front to the tail, half this
	PlateMax = 7, PlateMiddle = 0.2, -- never more; the middle one of three lies on its neighbours and opens this share
	Keel = 1.6, -- degrees the plates on its head ride on the kneading
	Lean = 2, Rise = 0.16, -- degrees and studs the hump breathes
	Ease = 0.32, -- studs it stands lower while it holds the middle one, so the neck always has some way to give
	Arrive = 0.3, -- studs it lifts as a mouthful comes in
	Haul = 2.6, -- degrees the hump goes back with a swallow, a beat behind the neck
	Notice = 30, -- studs: closer than this and it stops for a moment
	Freeze = 2.6, -- seconds it stops
	Listen = { 1.1, 0.4 }, -- seconds until the first feelers turn to who came near, and from one pair to the next
	StepTime = 1.5, StepHigh = 0.55, StepFar = 0.5, -- a leg moves with every other meal: seconds, studs up, studs aside
	Shift = 1, -- studs the body goes to the side that stands when a leg is up
	Load = { Drop = 0.5, Nose = 2.6, Tip = 3, Bob = 0.75, Rock = 3.2, Roll = 3, Slow = 0.62, Speed = 7, Damp = 0.42 }, -- Tip: degrees it leans to the side that stands; Bob, Rock, Roll: studs it goes down and up, degrees it nods, twice a stride, and rolls, once, all of it up to Slow strides a second; studs it sinks with two legs up, degrees it sags to the end that lost its leg; how fast that comes, and how much it swings past (1: not at all)
	Inert = 0.1, -- studs its body stays behind for each stud a second, a second, it gains, and runs on when it stops
	Taut = 0.88, -- share of its length from which the neck, when the head holds nobody, straightens more and more slowly
	Turn = { Chest = 9, Head = 40, Trunk = -9, Tail = { -12, -16, -20 } }, -- degrees for each radian a second it turns: the front looks into the turn, the rest comes after
	Trail = { Speed = { 6, 5, 4.2, 3.6 }, Damp = 0.42, Yaw = 12, Nod = 15, Most = 9, Joint = 0.65, Tip = 0.4, Carry = 0.35, Over = { 1.9, 4 } }, -- Joint, Tip: studs the joint of its end and its tip stay over the ground (it is that thick), Carry: more when it walks, Over: and so many more above somebody who lies there, from so far away; the tail, part by part: how fast it follows the part before, degrees for each stud it is behind, never more
	Head = { Speed = 5, Damp = 0.42, Most = 2.2, Tip = 7, Dip = 0.3, Swing = 0.9 }, -- Dip, Swing: studs it goes down after each step, and out to the side; the free head: how fast it follows the chest, studs it may be off, degrees it tips for each stud
	Swing = { Speed = { 10, 9, 8, 7.2, 6.5, 5.9, 5.4, 5 }, Damp = 0.4, Far = 30, Most = 24, Step = { Left = 13, Right = 9 }, Beat = { Left = 0, Right = 2.1 }, Back = 0.25 }, -- the free arms, piece by piece, the same; Back: share of it they swing back, where the first legs are; Step: degrees they swing with the legs, Beat: each at its own moment
	OverHigh = 2.4, Beside = 2.5, -- studs a foot goes up where someone lies on its way, and how far beside them it comes down
	Careful = 1.8, -- times as long as a plain step
	Splay = 1, -- and outward, this share of what it goes higher than a plain step, or its knee meets the long arm
	Floor = -3, -- the ground, in the axes of the root
	TailUp = 5, -- degrees each part of the tail is carried higher as it walks
	Yield = 38, -- degrees a long arm swings forward for each stud of that
	Over = { Lift = 0.4, Ahead = 25 }, -- a weapon while the knee behind it is up: this share of the way to its warning pose, and degrees forward
	Stride = 3, Air = 0.34, Pace = { 0.95, 2.2 }, WalkHigh = 0.9, -- walking: studs a foot stays down for, share of a stride it is up, seconds a stride
	Shut = 0.35, -- seconds its pad takes to line up with the arm, before the change
	Change = 1.1, Fast = 0.4, -- seconds an arm that let go takes to become a weapon, one arm after the other; and how fast it may change at all
	Bow = { Right = 24, Left = 28 }, -- degrees the heads of the outer two hang (the model's `seats`)
	Bend = 0.25, -- and how far the hump goes down with the middle one
	Go = { Lower = { 0.4, 2.9 }, Open = { 2.7, 3.7 }, Lift = { 3.5, 5.2 }, Shut = { 5, 6 }, End = 6.4 }, -- seconds: letting one sleeper go
	Own = { Middle = 1, Right = 0.92, Left = 0.84 }, -- each at its own speed, so no two go down together
	Haste = 1.6, -- so much faster in a fight
	Away = { 5.9, 10.2 }, Back = 8.5, Dark = 0.8, -- when beaten: it goes back so many studs between these seconds, and into the dark
	Finger = 4, -- meals between the moments all three sleepers move one hand
}

StooperMotion.ReleaseSeconds = 10

local rad, sin, pi = math.rad, math.sin, math.pi
local opened = { 0, 0, 0 } -- how far each ring of folds is open, this frame
local STILL, DOWN, STAY = Vector3.new(), Vector3.new(0, -1, 0), CFrame.new()
local SEEN = { Studs = 5e-4, Degrees = 0.02 } -- skin and plates keep the turn they have until it differs by this much: nobody sees less
local ROWS = 8 -- rows of swelling skin: 5 in the neck, 3 in the body
local SIDES = { "Left", "Right" }

type Swelling = { name: string, out: Vector3, row: number, last: number } -- last: how far it is out (degrees, for a plate), as its bone has it
type Fold = { name: string, inward: Vector3, ring: number, column: number }
type Plate = { name: string, axis: Vector3, row: number, share: number, keel: boolean, last: number }
type Leg = { -- at: the foot, from its place at rest; spot: where it likes to stand; a step goes from -> to in `long` seconds, `high` studs up
	names: { string }, side: number, fore: number, phase: number, stepped: boolean,
	at: Vector3, spot: Vector3, from: Vector3, to: Vector3, since: number, long: number, high: number, up: number,
}
type Palp = { base: string, tip: string, side: number, row: number, seed: number, rest: Vector3 }
type Strike = { move: string, side: string, aim: number, frame: number }
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, world: { [string]: CFrame }, sleepers: { [string]: any },
	swells: { Swelling }, folds: { Fold }, plates: { Plate }, legs: { Leg }, palps: { Palp }, springs: { [string]: any }, limbs: { [string]: any },
	t: number, lung: number, wave: number, meal: number, mealAt: number, mealLong: number, stopped: number, near: boolean, nearFor: number,
	free: { [string]: number }, form: { [string]: number }, shut: { [string]: number }, shown: { [string]: number }, slides: { [string]: Vector3 }, -- form: how far each arm is a weapon; shown: the same as its bones last had it; slides: where that moved the pieces of the arms
	leaving: number, back: number, stride: number, strike: Strike?, rows: { { bone: string, centre: Vector3 } },
	pearl: number, pearlAt: Vector3, dark: number, fade: number,
	offsets: { [string]: Vector3 }, seated: { [string]: CFrame }, -- from the parent's pivot to its own
	tail: { Vector3 }, -- degrees each part of the tail bends and turns, this frame
	felt: { number }, -- what each row of skin feels of the mouthful, this frame
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function StooperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, world = {}, sleepers = { Middle = {}, Right = {}, Left = {} },
		swells = {}, folds = {}, plates = {}, legs = {}, palps = {}, springs = {}, limbs = {},
		t = 0, lung = 0, wave = 0, meal = 0, mealAt = 1.2, mealLong = CFG.Meal[1], stopped = 0, near = false, nearFor = 0,
		free = { Middle = 0, Right = 0, Left = 0 }, form = { Right = 0, Left = 0 }, shut = { Right = 0, Left = 0 }, shown = { Right = 0, Left = 0 }, slides = {}, leaving = 0, back = 0, stride = 0, strike = nil, rows = {},
		pearl = 0, pearlAt = Vector3.new(), dark = 0, fade = 0, offsets = {}, seated = {}, felt = table.create(ROWS, 0), tail = {},
	}
	local middle: { [string]: Vector3 }, count: { [string]: number } = {}, {}
	local function gather(key: string, at: Vector3)
		middle[key] = (middle[key] or Vector3.new()) + at
		count[key] = (count[key] or 0) + 1
	end
	for name, part in parts do
		state.pose[name] = CFrame.new()
		if part.parent then
			state.offsets[name] = part.pivot - parts[part.parent].pivot
			state.seated[name] = CFrame.new(state.offsets[name])
		end
		local row = string.match(name, "^Swell(%d)[LR]")
		if row then gather("Swell" .. row, part.pivot) end
		local ring = string.match(name, "^Knead(%d)")
		if ring then gather("Knead" .. ring, part.pivot) end
	end
	for name, part in parts do
		local row, ring = string.match(name, "^Swell(%d)"), string.match(name, "^Knead(%d)")
		if row then
			local out = part.pivot - middle["Swell" .. row] / count["Swell" .. row]
			if out.Magnitude > 0.05 then table.insert(state.swells, { name = name, out = out.Unit, row = tonumber(row) :: number, last = 0 }) end
		elseif ring then
			local inward = flat(middle["Knead" .. ring] / count["Knead" .. ring] - part.pivot)
			table.insert(state.folds, { name = name, inward = inward.Unit, ring = tonumber(ring) :: number, column = string.byte(name, -1) - 65 })
		elseif part.hinge and (string.match(name, "^Plate") or string.match(name, "^Keel")) then
			table.insert(state.plates, {
				name = name, axis = part.hinge.Unit, row = tonumber(string.match(name, "%d+")) :: number,
				share = if string.match(name, "Mid$") then CFG.PlateMiddle else 1, keel = string.match(name, "^Keel") ~= nil, last = 0,
			})
		end
	end
	for n = 1, 3 do
		for s, side in SIDES do
			local leg = "Leg" .. n .. side
			if parts[leg .. "Foot"] then
				table.insert(state.legs, {
					names = { leg, leg .. "Knee", leg .. "Shin", leg .. "Foot" }, side = if s == 1 then -1 else 1, fore = 2 - n,
					phase = (3 - n) / 3 + (s - 1) * 0.42, stepped = false, -- a wave from the back to the front; the other side a little less than half a stride later, so they go in three soft beats of two
					at = Vector3.new(), spot = Vector3.new(), from = Vector3.new(), to = Vector3.new(), since = 1, long = 1, high = 0, up = 0,
				})
			end
			local palp = "Palp" .. n .. side
			if parts[palp] then table.insert(state.palps, { base = palp, tip = palp .. "Tip", side = if s == 1 then -1 else 1, row = 6 - n, seed = n * 2 + s, rest = (parts[palp .. "Tip"].pivot - parts[palp].pivot).Unit }) end
		end
	end
	for row, bone in { "Neck6", "Neck5", "Neck3", "Neck2", "Neck1", "Chest", "Chest", "Hump" } do
		state.rows[row] = { bone = bone, centre = middle["Swell" .. row] / count["Swell" .. row] }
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
	if math.abs(s.x - goal) < 1e-4 and math.abs(s.v) < 1e-3 then -- it is there: what only it moves need not be worked out
		s.x, s.v = goal, 0
		return goal
	end
	return MM.follow(s, goal, speed, dt)
end

-- The same, but it swings past and comes back (damp below 1): what hangs or drags behind.
local function swung(state: State, name: string, goal: number, speed: number, damp: number, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = goal, v = 0 }
		state.springs[name] = s
	end
	for _ = 1, if dt > 0.03 then 3 else 1 do
		local h = if dt > 0.03 then dt / 3 else dt
		s.v += (speed * speed * (goal - s.x) - 2 * damp * speed * s.v) * h
		s.x += s.v * h
	end
	return s.x
end

-- No more than `most` either way, and softly: near it, it only comes closer.
local function bounded(x: number, most: number): number
	return x / math.sqrt(1 + (x / most) ^ 2)
end

-- Puts a bone where its parent carries it, turned by `turn` (its own Transform), and keeps where that is.
local function place(state: State, name: string, turn: CFrame)
	local part = state.parts[name]
	if not part then return end
	local up = part.parent
	local base = if up then state.world[up] * state.seated[name] else CFrame.new(part.pivot)
	state.pose[name] = turn
	state.world[name] = if turn == STAY then base else base * turn
end

-- The same for a bone that carries nothing (skin, folds, plates, tips): nobody asks where it is, and there are over a hundred.
local function tilt(state: State, name: string, turn: CFrame)
	if state.parts[name] then state.pose[name] = turn end
end

-- The same, but `turn` is how it must stand in the axes of the root.
local function stand(state: State, name: string, turn: CFrame)
	local up = (state.parts[name] :: Part).parent :: string
	place(state, name, state.world[up]:ToObjectSpace(turn).Rotation)
end

-- `knee` turns the side it bends to; it only matters where the limb is nearly straight along it.
-- `give`, 0 to 1: how far the end may stay short of its place, so the limb straightens softly and never snaps tight.
-- A chain whose end stays put: `first` starts at its joint, `second` halfway, and `last` is at `to`, turned as `way`.
local function hold(state: State, names: { string }, first: number, second: number, last: number, to: Vector3, way: CFrame, roll: number, knee: CFrame?, give: number?)
	local parts = state.parts
	local up = parts[names[first]].parent :: string
	local held = state.world[up]
	local from = held * state.offsets[names[first]]
	local limb = state.limbs[names[first]]
	if not limb then
		limb = MM.limb(parts[names[first]].pivot, parts[names[second]].pivot, parts[names[last]].pivot)
		state.limbs[names[first]] = limb
	end
	if give and give > 0 then
		local far, tight = (to - from).Magnitude, limb.l1 + limb.l2
		local easy = CFG.Taut * tight
		if far > easy then
			local room = tight - easy
			local short = easy + room * (1 - math.exp((easy - far) / room))
			to = to:Lerp(from + (to - from) * (short / far), give)
		end
	end
	local one, two = MM.bend(limb, from, to, if knee then held.Rotation * knee else held, roll)
	for k, name in names do
		if k == last then stand(state, name, way) elseif k == second then stand(state, name, two) elseif k == first then stand(state, name, one)
		else place(state, name, STAY) end -- as the piece before it
	end
end

local ARMS = { Left = {}, Right = {} } :: { [string]: { string } }
for side, names in ARMS do
	for k = 1, 7 do names[k] = "Arm" .. side .. k end
	names[8] = "Pad" .. side
end
local TAIL = { "Tail1", "Tail2", "Tail3", "TailEnd" }
-- the names of the springs that have one for each piece or side
local KEY_X, KEY_Y, KEY_Z, KEY_TURN = {}, {}, {}, {}
for _, names in { ARMS.Left, ARMS.Right, TAIL } do
	for _, name in names do KEY_X[name], KEY_Y[name], KEY_Z[name], KEY_TURN[name] = name .. "X", name .. "Y", name .. "Z", name .. "Turn" end
end
local KEY_YIELD, KEY_OVER = { Left = "yieldLeft", Right = "yieldRight" }, { Left = "overLeft", Right = "overRight" }
local FRONT = { Left = "Leg1Left", Right = "Leg1Right" }

-- Lays the tail out as state.tail says, from this part on, `bend` degrees further up in Tail2 and Tail3 and `more` in its end.
local function trail(state: State, from: number, bend: number, more: number)
	for k = from, #TAIL do
		local name = TAIL[k]
		local a = state.tail[k]
		place(state, name, CFrame.Angles(rad(a.X - (if k == 1 then 0 elseif k == 4 then more else bend)), rad(a.Y), 0))
	end
end

-- How much higher the tail goes at a point because somebody lies under it.
local function crossed(at: Vector3, lying: { Vector3 }?): number
	local near = math.huge
	if lying then for _, body in lying do near = math.min(near, flat(at - body).Magnitude) end end
	local over = CFG.Trail.Over
	return over[1] * MM.smooth(1.4 * (1 - near / over[2]))
end

-- Nothing below 0, itself above, without a corner between.
local function above(x: number): number
	return math.log(1 + math.exp(8 * math.min(x, 20))) / 8
end

local HANDLED: { [string]: boolean } = {} -- the pieces of the arms: their slides are added where they are placed
for _, names in ARMS do for _, name in names do HANDLED[name] = true end end

-- Shows one arm as `form` says: hard plates and hooks, or the blade, slide out of it. Its bones keep that until it changes again.
local function arm(state: State, side: string, form: number)
	if math.abs(form - state.shown[side]) < 1e-4 then return end
	state.shown[side] = form
	local at = math.clamp(form, 0, 1) * ARMED.Steps
	local i = math.min(math.floor(at), ARMED.Steps - 1)
	local u = at - i
	for name, change in ARMED.Arms[side] do
		local v = change.slide
		if v then
			local a = 3 * i
			local slide = Vector3.new(v[a + 1] + (v[a + 4] - v[a + 1]) * u, v[a + 2] + (v[a + 5] - v[a + 2]) * u, v[a + 3] + (v[a + 6] - v[a + 3]) * u)
			if HANDLED[name] then state.slides[name] = slide else tilt(state, name, CFrame.new(slide)) end
		else
			local d, x = change.degrees, change.axis
			tilt(state, name, CFrame.fromAxisAngle(Vector3.new(x[1], x[2], x[3]), rad(d[i + 1] + (d[i + 2] - d[i + 1]) * u)))
		end
	end
end

local NECK = { "Neck1", "Neck2", "Neck3", "Neck4", "Neck5", "Neck6", "Head" }

---------------------------------------------------------------------------
-- The two long arms when they hold nobody: the direction of each of the eight pieces (the last is the pad), for the arm on
-- +X; the other one mirrors it. -Z is forward. They bend in front of the first pair of legs and never through them.
---------------------------------------------------------------------------
type Shape = { Vector3 }

local function shape(list: { { number } }): Shape
	local out = {}
	for i, v in list do out[i] = Vector3.new(v[1], v[2], v[3]).Unit end
	return out
end

local SHAPES: { [string]: Shape } = {
	-- hanging in front of it while it walks
	Hang = shape({ { 0.75, -0.1, -0.65 }, { 0.8, -0.25, -0.6 }, { 0.4, -0.85, -0.35 }, { 0.05, -0.95, -0.15 }, { -0.05, -0.9, -0.3 }, { -0.05, -0.6, -0.7 }, { 0, -0.35, -0.95 }, { 0, -0.2, -1 } }),
	-- raised, the pads open at the height of a head
	Ready = shape({ { 0.7, 0.1, -0.7 }, { 0.75, 0.2, -0.6 }, { 0.5, -0.5, -0.65 }, { 0.1, -0.78, -0.6 }, { -0.1, -0.7, -0.7 }, { -0.1, -0.3, -0.95 }, { 0, 0.1, -1 }, { 0, 0.3, -0.95 } }),
	-- the weapons. The sickle (left): held close by; high and spread, before it falls; down; and across its front
	SickleReady = shape({ { 0.65, 0.21, -0.73 }, { 0.62, 0.06, -0.78 }, { 0.31, -0.49, -0.82 }, { -0.06, -0.7, -0.71 }, { -0.1, -0.7, -0.7 }, { -0.15, -0.7, -0.7 }, { -0.15, -0.7, -0.7 }, { -0.15, -0.7, -0.7 } }),
	SickleAside = shape({ { 0.7, 0.28, -0.65 }, { 0.7, 0.19, -0.69 }, { 0.55, -0.34, -0.77 }, { 0.21, -0.65, -0.73 }, { 0.13, -0.68, -0.72 }, { 0.01, -0.7, -0.71 }, { 0, -0.71, -0.71 }, { 0, -0.71, -0.71 } }), -- further out, while somebody stands under its head
	SickleWarn = shape({ { 0.69, 0.69, -0.21 }, { 0.76, 0.57, -0.31 }, { 0.85, 0.05, -0.52 }, { 0.72, -0.43, -0.54 }, { 0.59, -0.64, -0.5 }, { 0.44, -0.78, -0.44 }, { 0.44, -0.79, -0.44 }, { 0.44, -0.79, -0.44 } }),
	Fall = shape({ { 0.6, 0.15, -0.8 }, { 0.5, 0.05, -0.86 }, { 0.35, -0.35, -0.87 }, { 0.2, -0.58, -0.8 }, { 0.08, -0.66, -0.75 }, { 0, -0.68, -0.73 }, { -0.03, -0.68, -0.73 }, { -0.03, -0.68, -0.73 } }),
	Cut = shape({ { 0.45, -0.1, -0.89 }, { 0.36, -0.4, -0.84 }, { 0, -0.75, -0.66 }, { -0.25, -0.66, -0.72 }, { -0.42, -0.55, -0.74 }, { -0.55, -0.42, -0.74 }, { -0.6, -0.32, -0.74 }, { -0.6, -0.32, -0.74 } }),
	-- the lash (right): reaching out before it; high and spread, while its plates run dark
	LashReady = shape({ { 0.76, -0.05, -0.65 }, { 0.69, -0.19, -0.7 }, { 0.23, -0.57, -0.79 }, { 0.07, -0.58, -0.81 }, { 0.37, -0.54, -0.76 }, { 0.59, -0.4, -0.7 }, { 0.61, -0.39, -0.69 }, { 0.61, -0.39, -0.69 } }),
	LashWarn = shape({ { 0.72, 0.67, -0.2 }, { 0.78, 0.55, -0.28 }, { 0.83, -0.19, -0.53 }, { 0.51, -0.73, -0.46 }, { 0.46, -0.79, -0.4 }, { 0.53, -0.76, -0.38 }, { 0.53, -0.76, -0.38 }, { 0.53, -0.76, -0.38 } }),
	-- it comes round at the height of a chest, its end trailing, and swings out past
	LashRound = shape({ { 0.5, -0.1, -0.85 }, { 0.6, -0.35, -0.7 }, { 0.6, -0.6, -0.5 }, { 0.62, -0.62, -0.48 }, { 0.68, -0.5, -0.52 }, { 0.72, -0.35, -0.6 }, { 0.72, -0.2, -0.66 }, { 0.72, -0.2, -0.66 } }),
	LashAcross = shape({ { 0.4, -0.1, -0.9 }, { 0.36, -0.35, -0.85 }, { 0.05, -0.62, -0.78 }, { -0.2, -0.64, -0.74 }, { -0.48, -0.5, -0.72 }, { -0.7, -0.32, -0.62 }, { -0.82, -0.15, -0.55 }, { -0.82, -0.15, -0.55 } }),
	LashPast = shape({ { 0.41, -0.08, -0.9 }, { 0.37, -0.3, -0.87 }, { 0.03, -0.58, -0.8 }, { -0.22, -0.58, -0.78 }, { -0.5, -0.42, -0.75 }, { -0.76, -0.2, -0.62 }, { -0.9, -0.02, -0.42 }, { -0.9, -0.02, -0.42 } }),
	-- high over its own back, the pad looking down at you
	Rear = shape({ { 0.76, 0.22, -0.6 }, { 0.73, 0.48, -0.48 }, { 0.56, 0.7, -0.44 }, { 0.26, 0.68, -0.69 }, { 0.02, 0.36, -0.93 }, { -0.1, -0.08, -1 }, { -0.06, -0.48, -0.88 }, { 0, -0.6, -0.8 } }),
	-- straight out and down
	Reach = shape({ { 0.45, -0.15, -0.85 }, { 0.2, -0.5, -0.85 }, { -0.04, -0.68, -0.74 }, { -0.12, -0.7, -0.72 }, { -0.14, -0.66, -0.75 }, { -0.12, -0.5, -0.86 }, { -0.05, -0.25, -0.95 }, { 0, -0.1, -1 } }),
	-- curled in again with what it holds
	Pull = shape({ { 0.6, 0, -0.75 }, { 0.6, -0.1, -0.75 }, { 0.25, -0.7, -0.65 }, { 0, -0.92, -0.35 }, { -0.1, -0.95, -0.1 }, { -0.12, -0.97, 0.12 }, { -0.2, -0.9, 0.35 }, { -0.25, -0.8, 0.5 } }),
}

---------------------------------------------------------------------------
-- Attacks, 60 frames a second. Each draws back, hangs perfectly still (still = from, to), then strikes: that is what a player reads.
-- keys: frame, shape (nil = raised), stretch (an arm is soft: it grows this much longer as it strikes).
-- lean: frame, studs the hump goes down, studs forward, degrees it turns to the side that strikes. lag: frames from one piece to the next.
---------------------------------------------------------------------------
type Key = { at: number, to: string?, long: number, roll: number? }
-- side: whose weapon it is. rest: how that arm is held between attacks. form: frame, how far the arm is a weapon (straight in between): the strike comes when it is one.
-- roll: degrees the arm turns about its own length, spread over its five outer pieces.
export type Move = { frames: number, hit: { number }, still: { number }, lag: number, keys: { Key }, lean: { { number } }, form: { { number } }, side: string?, rest: string }

local MOVES: { [string]: Move } = {
	Sweep = { -- the lash: far out and high; its plates run dark from the shoulder to the tip, steadily, and as the tip is dark it comes round low
		frames = 162, hit = { 76, 94 }, still = { 38, 70 }, lag = 0.9, side = "Right", rest = "LashReady",
		keys = { { at = 0, long = 1, roll = 100 }, { at = 34, to = "LashWarn", long = 1, roll = 100 }, { at = 66, to = "LashWarn", long = 1, roll = 100 }, { at = 80, to = "LashRound", long = 1, roll = 100 }, { at = 90, to = "LashAcross", long = 1, roll = 100 }, { at = 104, to = "LashPast", long = 1, roll = 100 }, { at = 154, long = 1, roll = 100 } },
		lean = { { 0, 0, 0, 0 }, { 36, 0.2, -0.4, 7 }, { 66, 0.2, -0.4, 7 }, { 88, 1.7, 0.9, -9 }, { 102, 1.5, 0.7, -7 }, { 154, 0, 0, 0 } },
		form = { { 0, 1 }, { 26, 0.3 }, { 34, 0.3 }, { 67, 1 }, { 162, 1 } },
	},
	Reap = { -- the sickle: up and out, the blade slides out to its point, then it falls and cuts across
		frames = 132, hit = { 60, 78 }, still = { 36, 54 }, lag = 0.7, side = "Left", rest = "SickleReady",
		keys = { { at = 0, long = 1, roll = 130 }, { at = 32, to = "SickleWarn", long = 1, roll = 55 }, { at = 52, to = "SickleWarn", long = 1, roll = 55 }, { at = 64, to = "Fall", long = 1, roll = 90 }, { at = 76, to = "Cut", long = 1, roll = 120 }, { at = 124, long = 1, roll = 130 } },
		lean = { { 0, 0, 0, 0 }, { 34, 0.3, -0.4, 6 }, { 52, 0.3, -0.4, 6 }, { 72, 1.6, 0.9, -8 }, { 84, 1.4, 0.7, -6 }, { 126, 0, 0, 0 } },
		form = { { 0, 1 }, { 24, 0.4 }, { 32, 0.4 }, { 52, 1 }, { 132, 1 } },
	},
	Grab = { -- to grip, the arm changes back first: high over its back, then straight out; the pad closes and the arm curls in
		frames = 156, hit = { 72, 84 }, still = { 48, 64 }, lag = 0.8, rest = "Ready",
		keys = { { at = 0, long = 1 }, { at = 42, to = "Rear", long = 1 }, { at = 62, to = "Rear", long = 1 }, { at = 74, to = "Reach", long = 1.36 }, { at = 84, to = "Reach", long = 1.34 }, { at = 112, to = "Pull", long = 1.05 }, { at = 150, long = 1 } },
		lean = { { 0, 0, 0, 0 }, { 44, 0.3, -0.5, 0 }, { 62, 0.3, -0.5, 0 }, { 76, 1.9, 1.1, 0 }, { 88, 1.8, 1, 0 }, { 112, 0.4, 0, 0 }, { 150, 0, 0, 0 } },
		form = { { 0, 1 }, { 42, 0 }, { 124, 0 }, { 156, 0.8 } },
	},
}
StooperMotion.Moves = MOVES
local AIM = { rad(-20), rad(12) } -- how far an arm turns outward and inward of straight ahead; further out it would go through a leg, so the creature turns

-- Between two directions, evenly.
local function mix(a: Vector3, b: Vector3, u: number): Vector3
	if u <= 0 or a == b then return a elseif u >= 1 then return b end
	local axis, angle = MM.align(a, b):ToAxisAngle()
	return CFrame.fromAxisAngle(axis, angle * u) * a
end

-- From one key to the next in one flow: through a key it goes on, and it stops only where two keys are alike (a pose that is held) or at the ends.
-- a, b, c, d: the values around it at the times p, q, r, s; b and c are the ones it is between. Numbers and directions alike.
local function flow(a: any, b: any, c: any, d: any, p: number, q: number, r: number, s: number, f: number, zero: any): any
	local long = r - q
	local u = math.clamp((f - q) / long, 0, 1)
	local out = if a == b or b == c or p == q then zero else (c - a) * (long / (r - p))
	local into = if c == d or b == c or r == s then zero else (d - b) * (long / (s - q))
	local u2, u3 = u * u, u * u * u
	return b * (2 * u3 - 3 * u2 + 1) + out * (u3 - 2 * u2 + u) + c * (3 * u2 - 2 * u3) + into * (u3 - u2)
end

local function strikeAt(move: Move, frame: number, k: number): (Vector3, number, number)
	local f = frame - move.lag * (k - 1)
	local keys = move.keys
	local i = #keys - 1
	while i > 1 and f < keys[i].at do i -= 1 end
	local a, b, c, d = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, #keys)]
	local way = flow(SHAPES[a.to or move.rest][k], SHAPES[b.to or move.rest][k], SHAPES[c.to or move.rest][k], SHAPES[d.to or move.rest][k], a.at, b.at, c.at, d.at, f, STILL)
	return way.Unit, flow(a.long, b.long, c.long, d.long, a.at, b.at, c.at, d.at, f, 0), flow(a.roll or 0, b.roll or 0, c.roll or 0, d.roll or 0, a.at, b.at, c.at, d.at, f, 0)
end

-- The same, evened out over a few frames, so an arm that swings on does not stop between two keys.
-- That is worked out once for each whole frame; between two of them it goes straight.
local EVEN = { { -4, 1 }, { -2, 2 }, { 0, 3 }, { 2, 2 }, { 4, 1 } }
type Aimed = { way: Vector3, long: number, roll: number }
local AIMED: { [Move]: { [number]: Aimed } } = {}
local function strikeOn(move: Move, whole: number, k: number): Aimed
	local list = AIMED[move]
	if not list then
		list = {}
		AIMED[move] = list
	end
	local key = whole * 8 + k
	local known = list[key]
	if known then return known end
	local sum, long, roll = Vector3.new(), 0, 0
	for _, e in EVEN do
		local way, l, turn = strikeAt(move, whole + e[1], k)
		sum += way * e[2]
		long += l * e[2] / 9
		roll += turn * e[2] / 9
	end
	known = { way = sum.Unit, long = long, roll = roll }
	list[key] = known
	return known
end

local function strikeDirection(move: Move, frame: number, k: number): (Vector3, number, number)
	frame = math.clamp(frame, 0, move.frames)
	local whole = math.floor(frame)
	local u = frame - whole
	local a = strikeOn(move, whole, k)
	if u == 0 then return a.way, a.long, a.roll end
	local b = strikeOn(move, whole + 1, k)
	return a.way:Lerp(b.way, u).Unit, a.long + (b.long - a.long) * u, a.roll + (b.roll - a.roll) * u
end

-- How far the arm is a weapon at a frame of the attack.
local function formed(move: Move, frame: number): number
	local keys = move.form
	for i = #keys - 1, 1, -1 do
		local a, b = keys[i], keys[i + 1]
		if frame >= a[1] then return a[2] + (b[2] - a[2]) * math.clamp((frame - a[1]) / (b[1] - a[1]), 0, 1) end
	end
	return keys[1][2]
end

local function lean(move: Move, frame: number, k: number): number
	local keys = move.lean
	local i = #keys - 1
	while i > 1 and frame < keys[i][1] do i -= 1 end
	local a, b, c, d = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, #keys)]
	return flow(a[k], b[k], c[k], d[k], a[1], b[1], c[1], d[1], frame, 0)
end

---------------------------------------------------------------------------
-- The sleepers' bodies
---------------------------------------------------------------------------
-- Where a sleeper is on its way down: the row of StooperFalls at `free` seconds, evenly between its samples. The result is reused.
local HERE: { [number]: number } = {}
local function along(list: { { number } }, free: number, share: number): { number }
	local at = math.clamp(free * FALLS.Rate + 1, 1, #list)
	local n = math.min(math.floor(at), #list - 1)
	local u = at - n
	local a, b, c, d = list[math.max(n - 1, 1)], list[n], list[n + 1], list[math.min(n + 2, #list)]
	for k = 1, #b do
		local p, q = (c[k] - a[k]) * 0.5, (d[k] - b[k]) * 0.5
		HERE[k] = (b[k] + u * (p + u * (3 * (c[k] - b[k]) - 2 * p - q + u * (2 * (b[k] - c[k]) + p + q)))) * share
	end
	return HERE
end

-- How far the head of a sleeper has gone from where it is held, in the axes of the creature's root.
local FACING: { [string]: CFrame } = {}
for name, turn in { Middle = 0, Right = 60, Left = -62 } do FACING[name] = CFrame.Angles(0, rad(turn), 0) end -- the model's `seats`
local function headGone(name: string, free: number): Vector3
	if free <= 0 then return Vector3.new() end
	local h = along(FALLS[name].Head, free, 0.001)
	return FACING[name] * Vector3.new(h[1], h[2], h[3])
end

local THIGH, SHIN = 0.82, 0.93 -- studs, an R15 body: hip to knee, knee to ankle

-- Degrees for hip, knee and ankle when the hip sinks this much and the foot stays flat where it is.
local function crouch(drop: number): (number, number, number)
	if drop <= 0.001 then return 0, 0, 0 end
	local far = THIGH + SHIN - drop
	local hip = math.deg(math.acos(math.clamp((THIGH * THIGH + far * far - SHIN * SHIN) / (2 * THIGH * far), -1, 1)))
	local shin = math.deg(math.acos(math.clamp((SHIN * SHIN + far * far - THIGH * THIGH) / (2 * SHIN * far), -1, 1)))
	return hip, -(hip + shin), shin
end

type Jolt = { shrug: number, twist: number, arms: number, knee: number }
-- A jolt runs through the body: the shoulders snap up, the chest twists, the arms are thrown after them, one knee gives way.
local JOLT: Jolt = { shrug = 0, twist = 0, arms = 0, knee = 0 } -- used again every time
local function jolts(state: State, since: number): Jolt
	local out = JOLT
	out.shrug, out.twist, out.arms, out.knee = 0, 0, 0, 0
	if since <= 0 or since > 2 * CFG.Again + CFG.JoltRise + CFG.JoltFall + 0.5 then return out end
	local size = 0.8 + 0.35 * MM.chance(state.meal + 11)
	local again = CFG.Second * size * (0.85 + 0.3 * MM.chance(state.meal + 20))
	for i, much in { size, again } do
		local t = since - (i - 1) * CFG.Again
		out.shrug += much * MM.pulse(t, CFG.JoltRise, CFG.JoltFall)
		out.twist += much * MM.pulse(t - 0.03, 0.09, 0.3)
		out.arms += much * MM.pulse(t - 0.05, 0.08, 0.3)
		if i == 1 then out.knee = much * MM.pulse(t - 0.09, 0.1, 0.3) end
	end
	return out
end

-- channel of StooperFalls -> joint, axis; and the joints that hang freely
local ADDS: { [number]: { any } } = {}
for i, channel in FALLS.Channels do
	if i > 4 then ADDS[i] = { string.sub(channel, 1, -2), string.byte(channel, -1) - 119 } end
end
local LIMBS = { "N", "RS", "LS", "RH", "LH", "RA", "LA" }

-- Lays a sleeper down over the pose it stands in, `free` seconds after it was let go. `name`: which of the three ways (Middle: onto the back, face up).
-- `breath`: 0 to 1. Other creatures lay theirs down with it too.
local function lay(s: any, name: string, free: number, breath: number)
	if free <= 0 then return end
	local go = CFG.Go
	-- laid down: onto its knees while head or pad still carry it, then over onto the ground, asleep
	local fall = FALLS[name]
	local p = along(fall.Turns, free, 0.1)
	local upright = math.max(0, 1 - math.abs(p[1]) / 60) -- what it does as it stands fades as it tips over
	local lying = CFrame.Angles(0, rad(p[4]), 0) * CFrame.Angles(0, 0, rad(-p[1])) * CFrame.Angles(0, rad(p[2]), 0) * CFrame.Angles(rad(p[3]), 0, 0)
	for _, limb in LIMBS do limb = s[limb]; limb[2] *= upright; limb[3] *= upright end
	s.N[1] *= upright
	for i = 5, #p do
		local to = ADDS[i]
		s[to[1]][to[2]] += p[i]
	end
	-- asleep, not dead: the chest lifts and sinks, clearly enough to be seen from above, while head and arms stay on the ground
	local rise = (0.5 + 0.5 * breath) * MM.between(free, go.Lift[2], go.End)
	s.chest = CFG.Chest[name] * rise
	local at = along(fall.Hips, free, 0.001)
	s.hips *= CFrame.new(at[1], at[2], at[3]) * lying
end
StooperMotion.lay = lay

local function dress(state: State, name: string, since: number, breath: number, fed: number)
	local s, free, go = state.sleepers[name], state.free[name], CFG.Go
	local mid = if name == "Middle" then fed else 0
	local j = jolts(state, since)
	local n = state.meal
	local right, left = (0.7 + 0.6 * MM.chance(n + 31)) * mid, (0.7 + 0.6 * MM.chance(n + 37)) * mid
	local way = if MM.chance(n + 43) < 0.5 then 1 else -1
	-- its hands go on trembling for a second, weaker and weaker
	local fades = MM.between(since, 0.3, 0.55) * (1 - MM.between(since, 0.9, CFG.TrembleTime)) * mid
	local shake = CFG.Tremble * fades * sin(since * 2 * pi * CFG.TrembleRate)
	local shook = CFG.Tremble * fades * sin(since * 2 * pi * CFG.TrembleRate * 0.91 + 1.4)
	local finger = if n % CFG.Finger == 2 then MM.swell(since, 2.2, 2.35, 2.4, 2.9) else 0
	local knee = CFG.Knee * j.knee * mid
	local tip = math.deg(math.atan(knee)) * way -- the hips tip to the side whose knee gives way; the hips are a stud apart
	local h, k, a = crouch(knee)
	local r, l = if way > 0 then 1 else 0, if way > 0 then 0 else 1
	local lazy = 1 - MM.between(free, go.Lower[1], go.Lower[2])
	s.shrugR, s.shrugL = CFG.Shrug * j.shrug * right, CFG.Shrug * j.shrug * left
	s.hips = CFrame.new(0, -0.03 * (1 - breath) * lazy - 0.5 * knee, 0) * CFrame.Angles(0, 0, rad(-tip))
	s.W = { (if name == "Middle" then 2.2 else 1.3) * breath * lazy + CFG.Arch * j.shrug * mid, CFG.Twist * j.twist * way * mid, tip }
	-- the heads stay under the folds and under the pads, whatever the chest does
	s.N = { -s.W[1] * lazy - (CFG.Bow[name] or 0), -s.W[2], 0 }
	s.RS = { 2 + 12 * j.arms * right, 0, 3 + 1.8 * breath * lazy + 46 * j.arms * right }
	s.LS = { 2 + 17 * j.arms * left, 0, -3 - 1.8 * breath * lazy - 46 * j.arms * left }
	s.RE, s.LE = { 7 + 40 * j.arms * right + shake + 14 * fades, 0, 0 }, { 7 + 40 * j.arms * left + shook + 14 * fades, 0, 0 }
	s.RW, s.LW = { 15 * finger * lazy - 28 * j.arms * right + shake, 0, 0.6 * shook }, { -28 * j.arms * left + shook, 0, 0.6 * shake }
	s.RH, s.LH = { h * r, 0, 2 + tip }, { h * l, 0, -2 + tip }
	s.RK, s.LK = { k * r, 0, 0 }, { k * l, 0, 0 }
	s.RA, s.LA = { a * r, 0, -2 }, { a * l, 0, 2 }
	s.chest = Vector3.new()
	lay(s, name, free, breath)
end

---------------------------------------------------------------------------
-- Its legs. A foot that is down stays exactly where it is on the ground, however the body moves.
---------------------------------------------------------------------------
local function step(leg: Leg, to: Vector3, long: number, high: number)
	leg.from, leg.to, leg.since, leg.long, leg.high = leg.at, to, 0, long, high
end

-- A step on the way: `high`, and where it lands, once whoever lies there is taken into account. `over`: how far the ground goes by meanwhile.
local function clear(foot: Vector3, from: Vector3, to: Vector3, over: Vector3, high: number, lying: { Vector3 }?): (Vector3, number)
	if not lying then return to, high end
	local a, b = flat(foot + from), flat(foot + to + over)
	for _ = 1, 2 do -- out of the way of one body may be into the next
		for _, body in lying do
			local off = b - flat(body)
			if off.Magnitude < CFG.Beside then
				local out = if off.Magnitude > 0.05 then off.Unit else Vector3.new(math.sign(foot.X), 0, 0)
				b = flat(body) + out * CFG.Beside
			end
		end
	end
	local way = b - a
	for _, body in lying do
		local u = math.clamp((flat(body) - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
		if (a + way * u - flat(body)).Magnitude < CFG.Beside + 0.4 then high = CFG.OverHigh end
	end
	return b - flat(foot) - over, high
end

-- velocity: studs a second the body goes over the ground, in its own axes. Returns which side is up, which end (front more), and how many legs.
local function tread(state: State, velocity: Vector3, turn: number, lying: { Vector3 }?, dt: number): (number, number, number)
	local speed = velocity.Magnitude + 6 * math.abs(turn)
	local pace = math.clamp(CFG.Stride / math.max((1 - CFG.Air) * speed, 0.01), CFG.Pace[1], CFG.Pace[2])
	local walking = speed > 0.3
	if walking then state.stride += dt / pace end
	local lifted, side, fore, up = false, 0, 0, 0
	for _, leg in state.legs do if leg.since < 0.6 * leg.long then lifted = true end end
	for _, leg in state.legs do
		local home = state.parts[leg.names[3]].pivot
		local over = velocity + Vector3.new(0, turn, 0):Cross(flat(home - Vector3.new(0, 0, 9)))
		local moved = over * dt
		if leg.since >= leg.long then
			local phase = (state.stride + leg.phase) % 1
			if phase >= CFG.Air then leg.stepped = false end
			if walking and phase < CFG.Air and not leg.stepped then
				leg.stepped = true
				local long = CFG.Air * pace
				local to, high = clear(state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - CFG.Air) * pace), over * long, CFG.WalkHigh * math.min(1, speed / 2), lying)
				if high > CFG.WalkHigh then -- a careful step takes longer
					long *= CFG.Careful
					to, high = clear(state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - CFG.Air) * pace), over * long, high, lying)
				end
				step(leg, to, long, high)
			elseif not walking and not lifted and (leg.at - leg.spot).Magnitude > 0.25 then
				lifted = true
				local to, high = clear(state.parts[leg.names[4]].centre, leg.at, leg.spot, Vector3.new(), CFG.StepHigh, lying)
				if (leg.at - to).Magnitude > 0.25 then step(leg, to, 0.8, high) end
			end
		end
		if leg.since < leg.long then
			leg.since = math.min(leg.since + dt, leg.long)
			leg.from -= moved -- both ends of a step are places on the ground
			local tall = leg.high > CFG.WalkHigh -- up first, then across, then down
			local u = if tall then MM.between(leg.since, 0.2 * leg.long, 0.8 * leg.long) else math.clamp((leg.since / leg.long - 0.06) / 0.88, 0, 1)
			if not tall then u = u * u * (3 - 2 * u) end
			leg.at = leg.from:Lerp(leg.to + over * (leg.long - leg.since), u)
			leg.up = leg.high * MM.swell(leg.since, 0, (if tall then 0.38 else 0.45) * leg.long, (if tall then 0.6 else 0.5) * leg.long, leg.long)
		else
			leg.at -= moved
			leg.up = 0
		end
		local off = math.min(1, leg.up * 2)
		side -= leg.side * off
		fore += leg.fore * off
		up += off
	end
	return side, fore, up
end

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------
function StooperMotion.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t, parts, G = state.t, state.parts, CFG.Go
	local mode = input.mode or "still"
	local look = input.look
	-- whom it holds: one line of time for each sleeper, forward to let go, backward to take up
	for name, at in state.free do
		local open = mode == "walking" or mode == "letting_go" or (mode == "fighting" and (if name == "Middle" then input.loose == true else not (input.keep and input.keep[name])))
		local pace = if mode == "letting_go" or mode == "still" then 1 else CFG.Haste
		if not open and (state.shut[name] or 0) > 0 then continue end -- it changes back before it grips
		state.free[name] = math.clamp(at + (if open then dt else -dt) * pace * CFG.Own[name], 0, G.End)
	end
	state.leaving = if mode == "letting_go" then state.leaving + dt else 0
	local free = state.free.Middle
	local lift = MM.between(free, G.Lift[1], G.Lift[2])
	local fed = soft(state, "fed", if free > 0 then 0 else 1, 7, dt)

	-- someone comes near: everything stops for a moment, then it goes on eating; the feelers have turned to who it is
	local near = look ~= nil and flat(look - Vector3.new(0, 0, 8)).Magnitude < CFG.Notice
	if near and not state.near and mode == "still" then state.stopped = CFG.Freeze end
	state.near = near
	state.nearFor = if near then state.nearFor + dt else 0
	state.stopped = if mode == "still" then math.max(0, state.stopped - dt) else 0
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
		local leg = state.legs[1 + math.floor(MM.chance(state.meal + 50) * #state.legs)]
		if mode == "still" and state.meal % 2 == 1 and leg and leg.since >= leg.long then -- a leg takes its weight off and feels for its place, or another
			local a = MM.chance(state.meal + 90) * 2 * pi
			if state.meal % 4 == 1 then leg.spot = if leg.spot.Magnitude > 0 then Vector3.new() else Vector3.new(math.cos(a), 0, sin(a)) * CFG.StepFar end
			step(leg, leg.spot, CFG.StepTime, CFG.StepHigh)
		end
	end
	local coming = since - state.mealLong -- up to the next swallow (0)

	-- what the folds, the neck and the hump feel of a mouthful
	local draw = fed * math.max(MM.swell(since, -CFG.Draw, -0.05, 0.05, 0.6), MM.swell(coming, -CFG.Draw, -0.05, 0.05, 0.6))
	local jolt = jolts(state, since).shrug * fed
	local function passing(row: number): number -- 1 (at the head) to 8 (in the hump)
		local middle = 0.25 + (row - 1) * CFG.RowStep
		return MM.smooth(1 - math.min(math.abs(since - middle), math.abs(coming - middle)) / CFG.RowWide) * fed
	end
	local full = soft(state, "full", fed * MM.swell(since, 1.9, 2.6, 2.7, 3.4), 2.2, dt) -- it sinks into the hump and is gone slowly

	-- the attack that plays, and how far each arm has given itself to it
	local moving = input.move and MOVES[input.move]
	if moving and input.move then
		local s = state.strike
		if not s or s.move ~= input.move or (input.frame or 0) < s.frame then
			local aim = input.aim or 0
			s = { move = input.move, side = moving.side or (if aim > 0.01 then "Left" else "Right"), aim = aim, frame = 0 }
			state.strike = s
		end
		s.frame = input.frame or 0
	end
	local strike = state.strike
	local act = soft(state, "act", if moving then 1 else 0, 16, dt)
	local sink, out, twist, after, poise = 0, 0, 0, 0, 0
	if strike then
		local m = MOVES[strike.move]
		sink, out, twist = lean(m, strike.frame, 2), lean(m, strike.frame, 3), lean(m, strike.frame, 4)
		after = lean(m, strike.frame - 5, 4) -- the hips lead, the back end comes after
		local side = act * (if strike.side == "Right" then -1 else 1)
		sink, out, twist, after = sink * act, out * act, twist * side, after * side
		poise = act * MM.swell(strike.frame, m.still[1] - 14, m.still[1], m.still[2], m.still[2] + 8) -- even its breath stops
	end

	-- breath: the sleepers first, the creature a beat later and slower
	state.lung += dt * go * (1 - poise)
	state.wave += dt * go * (1 - 0.8 * draw)
	local breath = sin(state.lung * 2 * pi / CFG.SleeperBreath)
	local echo = sin((state.lung - 1.3) * 2 * pi / CFG.Breath)
	local later = sin((state.lung - 1.9) * 2 * pi / CFG.Breath)
	local haul = soft(state, "haul", fed * CFG.Haul * MM.swell(since, 0.1, 0.8, 1.2, 2.6), 9, dt)
	local arrive = soft(state, "arrive", fed * CFG.Arrive * MM.swell(since, 1.4, 2.1, 2.2, 3.2), 9, dt)

	-- over the ground: with its walk, and backward into the dark once it has laid all three down
	local back = CFG.Back * MM.between(state.leaving, CFG.Away[1], CFG.Away[2])
	local over = (input.walk or Vector3.new()) + Vector3.new(0, 0, if dt > 0 then (back - state.back) / dt else 0)
	state.back = back
	local L, strides = CFG.Load, state.stride
	local stood, fore, up = tread(state, over, input.turn or 0, input.lying, dt)
	local side = swung(state, "side", bounded(stood, 0.9), 5, 0.6, dt)
	local high = 0
	for _, leg in state.legs do if leg.since < leg.long and leg.high > CFG.WalkHigh then high = 1 end end
	local firm = 1 - 0.45 * soft(state, "wary", high, 5, dt) -- it holds itself up while a foot goes high over somebody
	local load = swung(state, "load", up / 2, L.Speed, L.Damp, dt) -- its weight on the legs that stand
	local nose = swung(state, "nose", fore, L.Speed, L.Damp, dt)
	soft(state, "overX", over.X, 3, dt)
	soft(state, "overZ", over.Z, 3, dt)
	local behindX = swung(state, "behindX", -CFG.Inert * state.springs.overX.v, 5, 0.45, dt)
	local behindZ = swung(state, "behindZ", -CFG.Inert * state.springs.overZ.v, 5, 0.45, dt)
	local turning = soft(state, "turning", input.turn or 0, 3, dt)
	local walk = soft(state, "walk", math.min(1, over.Magnitude / 2.5), 4, dt)
	local gait = state.stride * 2 * pi
	local shift = 0.3 * soft(state, "shift", sin(state.lung * 0.37) + 0.6 * sin(state.lung * 0.23 + 1), 4, dt) * (1 - poise) + CFG.Shift * side
	local bow = CFG.Bend * MM.between(free, G.Lower[1], G.Lower[2]) * (1 - lift) -- it goes down with the one it lays down
	local laid = 0
	for _, name in SIDES do
		local f = state.free[name]
		laid = math.max(laid, MM.between(f, G.Lower[1], G.Lower[2]) * (1 - MM.between(f, G.Lift[1], G.Lift[2])))
	end
	bow = math.max(bow, 0.6 * CFG.Bend * laid)
	local tied = 0.3 + 0.7 * lift -- while its head is on a sleeper it cannot throw itself forward
	sink, out, twist, after = sink * tied, out * tied, twist * tied, after * tied
	bow += CFG.Ease * (1 - lift)
	local rear = lift * (1 - 0.6 * walk)

	-- body
	place(state, "Root", CFrame.new(0, 0, back))
	-- it heaves twice a stride, less when the strides are quick: so much weight does not turn round fast
	local quick = soft(state, "quick", if dt > 0 then (state.stride - strides) / dt else 0, 3, dt)
	local heave = walk * firm * math.min(1, (L.Slow / math.max(quick, 0.01)) ^ 1.5)
	local bob, rock, roll = L.Bob * heave * sin(2 * gait), L.Rock * heave * sin(2 * gait - 1), L.Roll * heave * sin(gait)
	local hump = Vector3.new(shift + behindX, CFG.Rise * echo - 0.05 * haul + arrive - bow - sink + 0.4 * rear - L.Drop * firm * load + bob, 0.06 * haul - 0.35 * bow - out + behindZ)
	place(state, "Hump", CFrame.new(hump) * CFrame.Angles(rad(CFG.Lean * 0.5 * echo + haul - 1.5 * bow - 1.2 * sink + 3 * rear - L.Nose * firm * nose + rock - 1.5 * behindZ), rad(twist + 1.6 * walk * sin(gait)), rad(0.6 * shift - L.Tip * firm * side + roll)))
	place(state, "Chest", CFrame.Angles(rad(CFG.Lean * later - 0.55 * haul + bow + sink + 3 * rear + 0.6 * L.Nose * firm * nose + L.Rock * heave * sin(2 * gait - 1.9)), rad(CFG.Turn.Chest * turning), rad(-1.1 * shift + 0.4 * (L.Tip * firm * side - roll))))
	place(state, "Trunk", CFrame.Angles(rad(-0.6 * echo - 0.7 * haul + 1.5 * bow + 1.2 * sink - 3 * rear + 0.7 * L.Nose * firm * nose - 1.6 * L.Rock * heave * sin(2 * gait - 2.6)), rad(-0.8 * after - 1.2 * walk * sin(gait - 0.7) + CFG.Turn.Trunk * turning), rad(-1.2 * shift)))
	-- the tail drags after the hump, each part after the one before it
	local T = CFG.Trail
	local aheadX, aheadY = hump.X, hump.Y
	local tail = state.tail
	for k, name in TAIL do
		local x, y = swung(state, KEY_X[name], aheadX, T.Speed[k], T.Damp, dt), swung(state, KEY_Y[name], aheadY, T.Speed[k], T.Damp, dt)
		local yaw, nod = bounded(T.Yaw * (x - aheadX), T.Most), bounded(T.Nod * (y - aheadY), T.Most)
		aheadX, aheadY = x, y
		if k < 4 then
			yaw += soft(state, KEY_TURN[name], CFG.Turn.Tail[k] * turning, 5 - k, dt)
			tail[k] = Vector3.new(-0.12 * haul - CFG.TailUp * walk - nod, 0.9 * sin(state.lung * 0.5 - k * 0.8) + 2.6 * walk * sin(gait - 0.7 - k * 0.7) + yaw, 0)
		else
			local flick = MM.swell(since, 2.6, 2.9, 3, 3.5) * (if state.meal % 5 == 2 then 1 else 0)
			tail[k] = Vector3.new(-4 * flick - nod, 7 * flick + 3 * walk * sin(gait - 3.5) + yaw, 0)
		end
	end
	trail(state, 1, 0, 0)
	-- where it would go into the ground its last three parts bend up, just enough: first the joint of the end, then the tip
	local world, tip = state.world, parts.TailEnd.centre * 2 - parts.TailEnd.pivot - parts.TailEnd.pivot
	local two, three, joint = world.Tail2.Position, world.Tail3.Position, world.TailEnd.Position
	local bend = above(CFG.Floor + T.Joint + T.Carry * walk + soft(state, "overJoint", crossed(joint, input.lying), 9, dt) - joint.Y) / math.max(2 * joint.Z - two.Z - three.Z, 2.5)
	trail(state, 2, math.deg(bend), 0)
	joint = world.TailEnd.Position
	local last = world.TailEnd * tip
	local rise = CFG.Floor + T.Tip + T.Carry * walk + soft(state, "overEnd", crossed(last, input.lying), 9, dt) - joint.Y
	local now, need = math.atan2(last.Y - joint.Y, last.Z - joint.Z), math.asin(math.clamp(rise / tip.Magnitude, -0.9, 0.9))
	trail(state, 4, math.deg(bend), math.deg(above(need - now)))
	for _, leg in state.legs do
		local shin = parts[leg.names[3]]
		hold(state, leg.names, 1, 2, 3, shin.pivot + Vector3.new(leg.side * CFG.Splay * math.max(0, leg.up - CFG.WalkHigh), leg.up, back) + leg.at, CFrame.Angles(rad(9 * leg.up - (if leg.high > CFG.WalkHigh then 0 else 7 * leg.up * math.cos(pi * leg.since / leg.long))), 0, 0), 0) -- the toes leave the ground last and come down first
	end

	-- the head sits on the middle sleeper's head and goes down with it; once that one is laid down it lifts straight up and
	-- hangs before the chest, blind, turning a little toward whoever is near. The neck gives between it and the chest
	local mouth = parts.Neck5
	local gone = headGone("Middle", free)
	local onto = mouth.pivot + gone + Vector3.new(0, 0.05 * jolt + 0.03 * draw, 0)
	local hang = state.world.Chest * CFrame.new(mouth.pivot - parts.Chest.pivot + Vector3.new(0, 0.3, -0.6))
	local yaw = 0
	if look and lift > 0 then yaw = math.clamp(math.atan2(-(look.X - hang.X), -(look.Z - hang.Z)), -0.5, 0.5) end
	yaw = soft(state, "yaw", yaw + rad(CFG.Turn.Head * (input.turn or 0)), 3, dt) + rad(3 * sin(state.lung * 0.6))
	-- free, it hangs from the neck by its own weight: it comes after the chest and swings past
	local D = CFG.Head
	local drag = Vector3.new(swung(state, "headX", hang.X + 2 * behindX + D.Swing * walk * sin(gait - 1), D.Speed, D.Damp, dt) - hang.X, swung(state, "headY", hang.Y + D.Dip * heave * sin(2 * gait - 0.6), D.Speed * 1.3, D.Damp, dt) - hang.Y, swung(state, "headZ", hang.Z + 2 * behindZ, D.Speed, D.Damp, dt) - hang.Z) * (lift * (1 - 0.8 * poise))
	drag /= math.sqrt(1 + (drag.Magnitude / D.Most) ^ 2)
	local at = onto:Lerp(Vector3.new(onto.X, hang.Y, onto.Z), lift):Lerp(hang.Position, MM.between(free, G.Lift[1] + 0.6, G.Lift[2] + 0.4)) + drag
	local face = CFrame.new():Lerp(CFrame.Angles(0, yaw, 0) * CFrame.Angles(rad(9 + 2.5 * later + D.Tip * drag.Z), 0, rad(2 * shift - D.Tip * drag.X)), lift)
	hold(state, NECK, 1, 3, 5, at, face, rad(5 * sin(state.lung * 0.8) + 3 * haul), CFrame.Angles(rad(35 * lift), 0, 0), MM.between(free, G.Open[1], G.Lift[1])) -- hanging, its first part points almost at the head

	-- the arms: a pad on a brow, or free, and then a weapon: the lash first, the sickle once that is done
	local warned = { Left = 0, Right = 0 }
	local waits = false
	for _, name in { "Right", "Left" } do
		local open = (mode == "fighting" and not (input.keep and input.keep[name])) or mode == "walking"
		local was = state.form[name]
		local goal, pace = 0, 1 / CFG.Fast
		if open and state.free[name] >= G.End then
			goal = 1
			if strike and strike.side == name and moving then
				goal = formed(MOVES[strike.move], strike.frame)
			else
				pace = 1 / CFG.Change
				if waits then goal = was end
				warned[name] = MM.swell(was, 0, 0.35, 0.75, 1)
			end
			if was < 0.99 and not moving then waits = true end
		elseif open and state.free[name] > 0 then waits = true end
		-- the pad lines up with the arm before anything comes out of it, and opens again only when all of it is back
		local shut = math.clamp(state.shut[name] + (if goal > 0 or was > 0 then dt else -dt) / CFG.Shut, 0, 1)
		state.shut[name] = shut
		state.form[name] = if shut < 1 and was == 0 then 0 else was + math.clamp(goal - was, -pace * dt, pace * dt)
		arm(state, name, state.form[name])
	end
	-- a pad on a brow, or free
	for index, name in SIDES do
		local names, f = ARMS[name], state.free[name]
		local loose = MM.between(f, G.Open[1] + 0.5, G.Lift[2]) -- straight up off the brow first, then away
		if loose < 1 then hold(state, names, 1, 3, 5, parts[names[5]].pivot + headGone(name, f) + Vector3.new(0, 0.85 * MM.between(f, G.Open[1], G.Open[2] + 0.2), 0), CFrame.new(), rad(3.5 * sin(state.lung * 0.62 + index * 2))) end
		if loose > 0 then
			local mirror = if name == "Left" then -1 else 1
			local calm = soft(state, "calm", if mode == "fighting" then 0 else 1, 3, dt / 2)
			local tall = 0
			for _, leg in state.legs do
				if leg.names[1] == FRONT[name] then tall = math.max(0, leg.up - CFG.WalkHigh) end
			end
			local knee = soft(state, KEY_YIELD[name], tall, 12, dt)
			local over = 0 -- a weapon goes up over the knee, and keeps ahead of it, until the foot is nearly down
			for _, leg in state.legs do
				if leg.names[1] == FRONT[name] and leg.since < leg.long and leg.high > CFG.WalkHigh and leg.since < 0.8 * leg.long then over = 1 end
			end
			over = soft(state, KEY_OVER[name], over, 20, dt)
			local yield = CFrame.Angles(rad(CFG.Yield * knee * (1 - state.form[name])), 0, 0) -- forward, out of the way of the knee that comes up behind it; a weapon is lifted over it
			local mine = if strike and strike.side == name then act else 0
			local aim = 0
			if strike then -- it draws back the same way every time and turns toward you only as it strikes
				local m = MOVES[strike.move]
				aim = math.clamp(strike.aim * mirror, AIM[1], AIM[2]) * mirror * MM.between(strike.frame, m.still[2], m.hit[1])
			end
			local before, last, long = state.world.Hump.Rotation, nil :: any, 1
			local S = CFG.Swing
			local x, z = hump.X + 2 * behindX, hump.Z + 2 * behindZ
			local fromX, fromZ = x, z
			local paced = S.Step[name] * walk * (1 - mine)
			local armed = state.form[name]
			local ahead = CFrame.Angles(0, rad(CFG.Over.Ahead * over * math.min(1, armed * 2)), 0)
			local aside = if name == "Left" then "SickleAside" else "LashReady"
			local weapon, warning = if name == "Left" then "SickleReady" else "LashReady", if name == "Left" then "SickleWarn" else "LashWarn"
			for k, piece in names do
				local part = parts[piece]
				local after = names[k + 1]
				local slid = state.slides[piece] or STILL
				local rest = if after then parts[after].pivot + (state.slides[after] or STILL) - part.pivot else DOWN -- the pad lies on a brow
				local size = (0.7 + 0.5 * k) * (1.3 - 0.6 * calm) * (1 - poise)
				-- each piece hangs from the one before and comes after it
				x, z = swung(state, KEY_X[piece], x, S.Speed[k], S.Damp, dt), swung(state, KEY_Z[piece], z, S.Speed[k], S.Damp, dt)
				local loosed = (1 - poise) * (1 - 0.5 * mine)
				local fore = -bounded(S.Far * (z - fromZ), S.Most) * loosed + paced * k / 8 * sin(gait + S.Beat[name] - k * 0.4)
				if fore < 0 then fore *= S.Back end
				local own = mine < 1 -- wholly given to an attack, only the attack says where it goes
				local way, roll = STILL, 0
				if own then
					local fall = CFrame.Angles(rad(fore), 0, rad(bounded(S.Far * (x - fromX), S.Most) * loosed * mirror))
					local sway = fall * CFrame.Angles(rad(size * sin(state.lung * 1.1 - k * 0.55 + index * 2)), rad(size * 0.7 * sin(state.lung * 0.83 - k * 0.5 + index)), 0)
					way = if armed < 0.5 then mix(SHAPES.Ready[k], SHAPES.Hang[k], calm) else STILL
					if armed > 0 then
						way = mix(mix(way, mix(SHAPES[weapon][k], SHAPES[aside][k], 1 - lift), math.min(1, armed * 2)), SHAPES[warning][k], math.max(warned[name], CFG.Over.Lift * over))
						roll = (if name == "Right" then 100 else 130 - 75 * warned[name]) * MM.smooth(armed * 2)
					end
					way = sway * way
					if knee > 0 then way = yield * way end
					if over > 0 then way = ahead * way end
				end
				local grown = 1
				if strike and mine > 0 then
					local to, l, turn = strikeDirection(MOVES[strike.move], strike.frame, k)
					way = mix(way, CFrame.Angles(0, aim * mirror * (if k == 1 then 0.5 else 1), 0) * to, mine)
					grown = 1 + (l - 1) * mine
					roll += (turn - roll) * mine
				end
				way = Vector3.new(way.X * mirror, way.Y, way.Z)
				-- from where the pad held it, to there
				local held = if loose < 1 then state.world[piece].Rotation else nil
				if held then way = mix(held * rest.Unit, way, loose) end
				local turned = MM.align((before * rest).Unit, way) * before
				if k == 8 then turned = turned:Lerp(before, MM.smooth(state.shut[name])) -- blade and tip sit on the last piece; the pad stays with it
				elseif k > 2 and roll ~= 0 then turned = CFrame.fromAxisAngle(way.Unit, rad(roll / 5)) * turned end
				if held then turned = held:Lerp(turned, math.min(1, loose * 3)) end
				local grow = if last then (part.pivot - parts[last].pivot) * (long - 1) else Vector3.new()
				place(state, piece, before:ToObjectSpace(turned) + (slid + grow))
				before, last, long = turned, piece, grown
			end
		end
	end

	-- the folds knead: the ring at the sleeper's neck first, then up; all of them draw tight before a swallow. To let go, they
	-- open from the lowest ring up, and close again when the head is well away
	local gulp = MM.swell(since, 0.04, 0.2, 0.3, 0.75) * fed -- the mouthful goes up through them
	local drawn = CFG.Squeeze * draw
	local kneading = CFG.Knead * (0.55 + 0.45 * go) * (0.4 + 0.6 * fed)
	for ring = 1, 3 do
		local late = (3 - ring) * 0.06
		opened[ring] = if free > 0 then MM.swell(free, G.Open[1] + late, G.Open[2] + late, G.Shut[1], G.Shut[2]) * (0.35 + 0.13 * ring) else 0 -- one after the other but close, or the dark inside comes through between two folds
	end
	for _, f in state.folds do
		local w = sin(state.wave * 2 * pi / CFG.KneadTime - (3 - f.ring) * 1.15 - f.column * 0.42)
		local part = opened[f.ring]
		local inward = kneading * (w - 0.35) + drawn - 0.2 * gulp * (if f.ring == 1 then 1 else 0.35) - part
		tilt(state, f.name, CFrame.new(f.inward * inward + Vector3.new(0, 0.4 * CFG.Knead * w + 0.06 * draw + 0.25 * part, 0)))
	end
	local felt = state.felt
	for row = 1, ROWS do felt[row] = passing(row) end
	for _, b in state.swells do
		local far = CFG.Swell[b.row] * felt[b.row]
		if math.abs(far - b.last) > SEEN.Studs then
			b.last = far
			tilt(state, b.name, CFrame.new(b.out * far))
		end
	end
	for _, p in state.plates do
		local open: number
		if p.keel then
			open = CFG.Keel * (1 + sin(state.wave * 2 * pi / CFG.KneadTime - 2.6 - p.row * 0.7)) + 2 * draw
		else
			-- rows 15 to 13 lie over the end of the neck and the front of the hump, the rest further back
			local row = 6 + (15 - p.row) * 0.55
			open = CFG.Plate * (1 + 0.5 * echo) + CFG.PlateSwallow * passing(row) + CFG.PlateFull * full * math.clamp((p.row - 7) / 4, 0, 1)
				+ CFG.PlateWalk * walk * (1 + sin(2 * gait - (15 - p.row) * 0.75))
		end
		open = math.clamp(open, 0, CFG.PlateMax) * p.share
		if math.abs(open - p.last) > SEEN.Degrees then
			p.last = open
			tilt(state, p.name, CFrame.fromAxisAngle(p.axis, rad(open)))
		end
	end
	-- the thin feelers on the neck: spread as the mouthful goes by, else one of them taps now and then; they turn to who is near, pair after pair
	for _, p in state.palps do
		local up = state.world[parts[p.base].parent :: string]
		local by = felt[p.row]
		local beat = state.lung * 0.45 + MM.chance(p.seed) * 7
		local turn = math.floor(beat)
		local tap = if MM.chance(turn * 7 + p.seed) < 0.3 then MM.swell(beat - turn, 0.1, 0.25, 0.3, 0.55) else 0
		local heed = soft(state, p.base, if state.nearFor > CFG.Listen[1] + CFG.Listen[2] * (5 - p.row) then 1 else 0, 1.8, dt)
		local toward: CFrame?, more: CFrame? = nil, nil
		if look and up and heed > 0.001 then state.springs[p.base].to = look end
		local to = state.springs[p.base].to
		if to and heed > 0.001 then
			local here = up * state.offsets[p.base]
			local axis, angle = MM.align(p.rest, (up.Rotation:Inverse() * (to - here)).Unit):ToAxisAngle()
			local turned = CFrame.fromAxisAngle(axis, math.min(angle, rad(36)) * heed)
			toward = turned
			more = CFrame.fromAxisAngle(axis, math.clamp(angle - rad(20), 0, rad(55)) * heed)
		end
		local spread = CFrame.Angles(0, 0, rad(p.side * (13 * by + 5 * tap + 8 * heed))) * CFrame.Angles(rad(2 * sin(state.lung * 0.7 + p.seed)), 0, 0)
		local bent = CFrame.Angles(rad(-10 * by - 22 * tap), 0, rad(p.side * 6 * by))
		place(state, p.base, if toward then toward * spread else spread)
		tilt(state, p.tip, if more then more * bent else bent)
	end

	-- the pearl light: out of the sleeper's brow as it jolts, through the folds, up with the mouthful, gone in the hump
	local row = 1 + (since - 0.25) / CFG.RowStep
	state.pearl = fed * MM.swell(row, -1, 0.2, 5.5, 8)
	local r = math.clamp(math.floor(row), 1, ROWS - 1)
	local function middle(k: number): Vector3
		local q = state.rows[k]
		return state.world[q.bone] * (q.centre - parts[q.bone].pivot)
	end
	state.pearlAt = if row < 1 then (Vector3.new(0, 1.6, 0) + gone):Lerp(middle(1), MM.between(row, -1, 1)) else middle(r):Lerp(middle(r + 1), math.clamp(row - r, 0, 1))
	state.dark = CFG.Dark * MM.between(state.leaving, CFG.Away[1] + 0.7, CFG.Away[2] - 0.6)
	state.fade = MM.between(state.leaving, CFG.Away[2] - 0.7, StooperMotion.ReleaseSeconds)
	for name in state.sleepers do dress(state, name, since, breath, fed) end
	return state.pose, state.sleepers
end

return StooperMotion
