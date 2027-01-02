--!strict
-- Purpose: how the FieldKeeper moves without a sleeper: low over the ground like a bug, and up like a snake only to strike. Maths only.
-- Dependencies: MotionMath, StrikeFlow (attacks), KeeperMotion (plates, eyes, arms at rest).
-- Public: KeeperCrawl.new(parts, seed?) -> state; update(state, dt, input) -> pose, extra; Moves, Lower, RiseSeconds.
--
-- parts and pose are KeeperMotion's: studs from the root, which here is an empty point 3 studs above the ground under its middle, forward -Z.
-- Its feet stay where they are on the ground; the spine follows the way the head went, one piece after the other.
-- On a sleeper KeeperMotion moves it alone; nothing here changes that.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local KM = require(script.Parent:WaitForChild("KeeperMotion")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any

type Part = { parent: string?, pivot: Vector3, centre: Vector3, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? }
export type Input = {
	root: CFrame, -- upright, in the world
	look: Vector3?, -- the head of whoever is nearest, in the world
	up: boolean?, -- it stands up to fight: from RiseSeconds before the first attack until after the last
	move: string?, frame: number?, -- an attack of KeeperCrawl.Moves and its frame, 60 a second; the next may cut in from its `next` on, the arm that struck swings on by itself
	near: number?, -- studs to whom the attack is meant for, as it began: the arms reach them, the head stops before them
	hurt: boolean?,
}

local KeeperCrawl = {}

local CFG = {
	Hip = 3, -- studs from the ground to the root
	Low = 1.36, Walk = 0.2, -- studs from the ground to the middle of the trunk at rest, and higher on its way
	Middle = 1.6, -- studs the trunk's joint lies behind the root
	-- how each part of the spine lies, degrees about the side axis against the horizon (90 = as on a sleeper, upright)
	Lie = { Trunk = -96, Neck = -40, Crown = 56.5, Head = 34, Tail = -84, TailEnd = -66 },
	Notice = 26, Stare = 9, Peer = 14, -- studs: closer than the first it stops feeding its way and turns its head; degrees the front comes up then, and how much more the head, until its eyes look out from under the shell
	Part = 0.4, -- how far the folds, shut with no head between them, part again when its shell stands open, in shares
	Tuck = { Tip = 0.46, Hem = 0.62 }, -- studs each length of a fold draws up into the one above it while the head lies low
	HalfLater = 0.015, HalfQuick = 24, -- seconds the second comes after the first; how fast they are
	-- The shell parts slowly by this share, snaps wide open at this share of the wind-up within so many frames, and quivers: how much, how often a second, seconds until it is still
	Shell = { Slow = 0.3, At = 0.5, Snap = 7, Quiver = 0.04, Often = 13, Still = 0.3 },
	Breath = 4.2, Heave = 0.05,
	Cycle = 3.4, Swing = 0.38, StepHigh = 0.42, Lead = 0.62, -- studs in which every leg steps once, the share it is up, studs up, studs ahead of its spot
	Wave = 0.17, -- of a cycle from one pair to the pair before it: the steps run from the tail to the head
	Loose = 0.35, Tidy = 0.18, StepLeast = 0.13, StepMost = 0.32,
	Snake = 5, SnakeTail = 9, -- degrees the spine swings to the sides as it walks, and its tail
	Ripple = { Head = -1, Crown = 1, Neck = 2.4, Trunk = 4, Tail = 7, TailEnd = 11 }, -- degrees each part rises and sinks, in the wave of the legs
	Plates = 0.27, -- studs the skin under a row of plates comes up as the wave goes by
	Brake = 0.32, -- studs the body runs on over its feet as it stops dead
	-- the long arms are its front legs on the way: studs from the shoulder ahead and to the side where a tip comes down, what it is up, and how far it may fall behind; at rest: how far ahead it feels, and how fast it gets there
	Pull = { Ahead = 4.5, Wide = 1.9, High = 0.7, Swing = 0.4, Lead = 0.8, Most = 2.5, Feel = 5.1, Calm = 5 },
	Follow = { Head = 9, Crown = 8, Neck = 6.5, Trunk = 5, Tail = 3.6, TailEnd = 2.8 }, -- how fast each part turns the way the root turned
	BendMost = { Head = 34, Crown = 24, Neck = 14, Trunk = 0, Tail = 26, TailEnd = 44 }, -- degrees it may lag behind or lead
	Slide = 0.3, -- studs a stiff leg may slide along itself to keep its foot down
	-- rearing up
	Press = 0.15, PressDown = 0.16, PressBack = 0.8, PressHead = 9, -- seconds it first presses flat and draws its head back; studs; degrees
	Lower = 1.4, -- studs it stays lower than on a sleeper: the tail lies on the ground
	Rear = { Neck = 14, Crown = 26, Head = 8, Tail = -48, TailEnd = 14 }, -- degrees added to the pose on a sleeper
	Ahead = 2.1, -- studs it stands further forward than the root when up
	Rise = 0.85, Sink = 0.6, -- seconds each part takes to go up, and to pour down again
	RiseLater = { Tail = 0.08, TailEnd = 0.1, Trunk = 0.12, Neck = 0.3, Crown = 0.46, Head = 0.58 }, -- seconds: it rolls up from the tail...
	SinkLater = { Head = 0, Crown = 0.06, Neck = 0.13, Trunk = 0.18, Tail = 0.26, TailEnd = 0.32 }, -- ...and pours down head first
	-- a strike runs through it from the tail to the head. Degrees each part draws back into an S, and then throws forward; to the side: it winds up away from the blow and unwinds with it
	Draw = { TailEnd = 6, Tail = -3, Trunk = 13, Neck = 19, Crown = -19, Head = -11 }, Throw = { TailEnd = -8, Tail = 12, Trunk = -15, Neck = -17, Crown = 6, Head = 17 },
	Wind = { TailEnd = 16, Tail = 10, Trunk = 13, Neck = 8, Crown = 7, Head = -20 },
	Late = { TailEnd = 0, Tail = 1.5, Trunk = 3, Neck = 5.5, Crown = 8, Head = 10.5 }, -- frames
	Back = 1.7, Lunge = 2.8, -- studs all of it goes back before a strike and forward with it
	Up = 0.55, Down = 0.32, -- studs it grows before a strike from above, and sinks before one from the side
	Whip = 1.7, -- frames each piece of an arm comes after the one before it
	Along = 0.55, -- how much of the trunk's turning the arms take along
	Tremble = 3, -- degrees the end of an arm trembles as the strike draws near
	Carry = 0.3, -- seconds in which an attack takes over from the one before
	Gather = 0.7, -- studs the front legs spread as it builds up, and close in as it strikes
	Weave = { Trunk = 5, Neck = -7, Crown = -5, Head = 6, Tail = 5, TailEnd = 8 }, WeaveTime = 2.6, -- degrees it sways between two strikes; seconds
	Spread = 1.1, -- studs the front legs stand away from where they hold a sleeper
	Face = { Vector3.new(0.65, -1.2, -2.15), Vector3.new(-0.65, -1.2, -2.15) }, -- the front ends of its shut shell, from the joint of the head
	Gap = 2.2, GapEase = 0.35, HoldBack = 5.8, -- studs its head stays before the middle of whoever it strikes; how softly it is stopped; the most all of it is held back for that
	GapQuick = 11, -- how fast it is let go again
	Curl = { Neck = 57, Crown = -20, Head = -83 }, CurlQuick = 20, -- degrees; how fast
	Aside = { Head = 1, Crown = 0.4 }, -- shares of the attack's `aside`
	Floor = 0.16, -- studs the long arms stay above the ground
}
-- Its attacks. Each builds up all the way to the strike, first fast, then slower and tighter; the strike runs from the tail through the back
-- into the arm; the arm swings past, and settles into whatever comes next. arm: +1, -1 or 0 (both); turn: which way the body winds up, and how far; next: from here on another attack may begin. keys: when the first piece of the arm is
-- where (the last one is there 6 x CFG.Whip frames later); aside: degrees the head turns out of the way of its own arm as it strikes; curls: its neck arches back and its head bows (CFG.Curl) instead of thrusting forward, so that it stands over somebody; gap: instead of CFG.Gap; comes: studs it slides closer than it would, until the gap is that; body: frame, drawn back (above 0) or thrown forward (below), wound up to the side, raised.
type Move = { frames: number, hit: { number }, next: number, arm: number, turn: number, strike: number, aside: number?, curls: boolean?, gap: number?, comes: number?, keys: { any }, body: { { number } } }
local MOVES: { [string]: Move } = {
	Lash = { -- the arm goes down and back, up behind it and over its head: a full circle, down on whoever stands before it
		frames = 128, hit = { 64, 76 }, next = 88, arm = 1, turn = -1, strike = 46, aside = 16,
		keys = { { at = 0 }, { at = 13, to = "Gather" }, { at = 27, to = "Rear" }, { at = 46, to = "Cock" }, { at = 53, to = "Over" }, { at = 60, to = "Hit" }, { at = 68, to = "Past" }, { at = 84, to = "Spent" }, { at = 118 } },
		body = { { 0, 0, 0, 0 }, { 15, 0.55, 0.4, 0.2 }, { 30, 0.92, 0.85, 0.8 }, { 44, 1.12, 1.1, 1 }, { 57, -0.85, -0.6, 0 }, { 66, -1.12, -1, -0.6 }, { 80, -0.72, -0.7, -0.3 }, { 100, -0.15, -0.15, 0 }, { 118, 0, 0, 0 } },
	},
	Sweep = { -- it sinks and turns away, the arm far out behind it; then all of it unwinds, and the arm comes round at hip height
		frames = 134, hit = { 66, 82 }, next = 94, arm = -1, turn = 1.4, strike = 50,
		keys = { { at = 0 }, { at = 12, to = "Slip" }, { at = 28, to = "Out" }, { at = 50, to = "Behind" }, { at = 57, to = "Side" }, { at = 64, to = "Front" }, { at = 72, to = "Cross" }, { at = 88, to = "Loose" }, { at = 124 } },
		body = { { 0, 0, 0, 0 }, { 16, 0.4, 0.55, -0.4 }, { 32, 0.72, 0.95, -0.8 }, { 48, 0.85, 1.15, -1 }, { 61, -0.45, -0.5, -0.6 }, { 71, -0.8, -1.1, -0.5 }, { 86, -0.5, -0.75, -0.2 }, { 106, -0.1, -0.15, 0 }, { 124, 0, 0, 0 } },
	},
	Embrace = { -- both arms open like wings as it goes up to its full height; then it falls forward and they close from both sides
		frames = 162, hit = { 84, 102 }, next = 126, arm = 0, turn = 0, strike = 64, curls = true, gap = 0.7, comes = 1,
		keys = { { at = 0 }, { at = 14, to = "Fold" }, { at = 34, to = "Wings" }, { at = 64, to = "High" }, { at = 72, to = "Open" }, { at = 80, to = "Clasp" }, { at = 88, to = "Close" }, { at = 100, to = "Tight" }, { at = 110, to = "Clasp" }, { at = 124, to = "Spent" }, { at = 150 } },
		body = { { 0, 0, 0, 0 }, { 14, -0.12, 0, -0.5 }, { 38, 0.9, 0, 0.8 }, { 62, 1.2, 0, 1.2 }, { 77, -0.9, 0, 0 }, { 87, -1.2, 0, -0.7 }, { 108, -1.1, 0, -0.7 }, { 122, -0.6, 0, -0.3 }, { 136, -0.15, 0, 0 }, { 150, 0, 0, 0 } },
	},
}
-- where the seven pieces of the arm at +X point, -Z forward; the other arm mirrors it
local SHAPES = {
	Gather = FLOW.shape({ { 0.9, -0.1, 0 }, { 0.9, -0.35, 0.1 }, { 0.6, -0.7, 0.4 }, { 0.35, -0.7, 0.65 }, { 0.25, -0.5, 0.85 }, { 0.2, -0.3, 0.95 }, { 0.2, 0, 1 } }),
	Rear = FLOW.shape({ { 0.9, 0.3, 0.1 }, { 0.85, 0.45, 0.2 }, { 0.6, 0.6, 0.55 }, { 0.35, 0.55, 0.8 }, { 0.2, 0.35, 0.95 }, { 0.1, 0.1, 1 }, { 0.1, -0.2, 1 } }),
	Cock = FLOW.shape({ { 0.85, 0.5, 0 }, { 0.7, 0.75, 0.1 }, { 0.35, 0.93, 0.15 }, { 0.1, 0.95, 0.35 }, { 0, 0.75, 0.7 }, { -0.05, 0.3, 0.95 }, { -0.05, -0.3, 0.95 } }),
	Over = FLOW.shape({ { 0.85, 0.35, -0.35 }, { 0.6, 0.6, -0.5 }, { 0.2, 0.85, -0.5 }, { 0, 0.9, -0.4 }, { -0.05, 0.9, -0.35 }, { -0.05, 0.9, -0.3 }, { 0, 0.9, -0.25 } }),
	Hit = FLOW.shape({ { 0.8, -0.05, -0.6 }, { 0.45, -0.05, -0.9 }, { 0.05, -0.15, -1 }, { -0.15, -0.25, -1 }, { -0.2, -0.3, -0.95 }, { -0.2, -0.3, -0.95 }, { -0.15, -0.25, -1 } }),
	Past = FLOW.shape({ { 0.75, -0.3, -0.6 }, { 0.5, -0.45, -0.75 }, { 0.1, -0.6, -0.8 }, { -0.2, -0.6, -0.75 }, { -0.45, -0.55, -0.65 }, { -0.6, -0.5, -0.5 }, { -0.7, -0.4, -0.4 } }),
	Spent = FLOW.shape({ { 0.85, -0.1, -0.5 }, { 0.75, -0.25, -0.65 }, { 0.4, -0.55, -0.75 }, { 0.1, -0.65, -0.75 }, { -0.1, -0.6, -0.75 }, { -0.2, -0.45, -0.85 }, { -0.25, -0.3, -0.9 } }),
	Slip = FLOW.shape({ { 0.85, -0.1, -0.4 }, { 0.8, -0.3, -0.5 }, { 0.5, -0.65, -0.5 }, { 0.3, -0.75, -0.3 }, { 0.3, -0.7, 0 }, { 0.4, -0.55, 0.3 }, { 0.5, -0.3, 0.6 } }),
	Out = FLOW.shape({ { 0.95, 0, -0.25 }, { 0.97, 0.05, -0.25 }, { 0.97, 0, -0.2 }, { 0.97, 0.05, -0.15 }, { 0.95, 0.15, -0.1 }, { 0.92, 0.3, 0 }, { 0.85, 0.5, 0.1 } }),
	Behind = FLOW.shape({ { 0.95, 0.2, -0.05 }, { 0.93, 0.35, 0 }, { 0.9, 0.4, 0.05 }, { 0.85, 0.5, 0.1 }, { 0.72, 0.68, 0.15 }, { 0.5, 0.85, 0.2 }, { 0.15, 1, 0.2 } }),
	Side = FLOW.shape({ { 0.95, -0.1, -0.15 }, { 0.95, -0.15, -0.15 }, { 0.97, -0.2, -0.05 }, { 0.97, -0.2, 0 }, { 0.97, -0.2, 0 }, { 0.97, -0.15, 0 }, { 0.97, -0.1, 0 } }),
	Front = FLOW.shape({ { 0.8, -0.1, -0.55 }, { 0.6, -0.15, -0.8 }, { 0.35, -0.25, -0.9 }, { 0.2, -0.25, -0.95 }, { 0.15, -0.2, -0.97 }, { 0.15, -0.15, -0.97 }, { 0.15, -0.1, -0.97 } }),
	Cross = FLOW.shape({ { 0.7, -0.1, -0.65 }, { 0.35, -0.2, -0.9 }, { -0.15, -0.35, -0.95 }, { -0.5, -0.35, -0.8 }, { -0.75, -0.25, -0.6 }, { -0.9, -0.1, -0.4 }, { -0.95, 0.05, -0.2 } }),
	Loose = FLOW.shape({ { 0.8, -0.1, -0.55 }, { 0.65, -0.25, -0.75 }, { 0.2, -0.55, -0.85 }, { -0.15, -0.6, -0.8 }, { -0.4, -0.5, -0.75 }, { -0.5, -0.35, -0.75 }, { -0.5, -0.2, -0.8 } }),
	Fold = FLOW.shape({ { 0.85, -0.15, -0.4 }, { 0.8, -0.4, -0.4 }, { 0.45, -0.8, -0.3 }, { 0.15, -0.9, -0.3 }, { -0.05, -0.8, -0.5 }, { -0.1, -0.5, -0.8 }, { -0.1, -0.1, -1 } }),
	Wings = FLOW.shape({ { 0.95, 0.2, 0.05 }, { 0.95, 0.35, 0.1 }, { 0.92, 0.4, 0.1 }, { 0.9, 0.35, 0.1 }, { 0.9, 0.2, 0.05 }, { 0.9, 0, -0.1 }, { 0.85, -0.2, -0.2 } }),
	High = FLOW.shape({ { 0.9, 0.4, 0.15 }, { 0.85, 0.55, 0.25 }, { 0.75, 0.6, 0.35 }, { 0.65, 0.65, 0.4 }, { 0.5, 0.75, 0.4 }, { 0.3, 0.9, 0.3 }, { 0.05, 1, 0.1 } }),
	Open = FLOW.shape({ { 0.95, 0.15, -0.2 }, { 0.93, 0.25, -0.25 }, { 0.93, 0.3, -0.2 }, { 0.93, 0.3, -0.15 }, { 0.93, 0.3, -0.1 }, { 0.93, 0.3, -0.1 }, { 0.93, 0.3, -0.1 } }),
	Clasp = FLOW.shape({ { 0.85, 0, -0.5 }, { 0.6, 0, -0.8 }, { 0.5, -0.1, -0.85 }, { 0.42, -0.15, -0.9 }, { 0.38, -0.15, -0.93 }, { 0.35, -0.1, -0.95 }, { 0.3, -0.1, -0.95 } }),
	Close = FLOW.shape({ { 0.85, -0.15, -0.55 }, { 0.5, -0.2, -0.85 }, { 0.35, -0.24, -0.93 }, { 0.1, -0.2, -1 }, { -0.12, -0.1, -1 }, { -0.9, 0, -0.45 }, { -1, 0, 0 } }),
	Tight = FLOW.shape({ { 0.85, -0.15, -0.55 }, { 0.5, -0.2, -0.85 }, { 0.34, -0.24, -0.93 }, { 0.08, -0.2, -1 }, { -0.3, -0.1, -1 }, { -1, 0, -0.15 }, { -1, 0, 0.1 } }),
}
KeeperCrawl.Moves = MOVES
KeeperCrawl.Lower = CFG.Lower
KeeperCrawl.RiseSeconds = CFG.RiseLater.Head + CFG.Rise

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local SPINE = { "Trunk", "Neck", "Crown", "Head", "Tail", "TailEnd" }

type Leg = {
	near: string, far: string?, parent: string, side: number, rank: number, hip: Vector3, knee: Vector3?, tip: Vector3,
	spot: Vector3, foot: Vector3?, from: Vector3, since: number, long: number, up: boolean, stays: boolean, back: number?,
}
type Arm = { names: { string }, rest: { Vector3 }, long: { number }, side: number, foot: Vector3?, from: Vector3, since: number, step: number, up: boolean, blow: Move?, frame: number, ways: { Vector3 }, was: { Vector3 }, line: { Vector3 }, over: number }
export type State = {
	parts: { [string]: Part }, motion: any, pose: { [string]: CFrame }, springs: { [string]: any }, yaw: { [string]: any }, legs: { Leg }, arms: { Arm }, folds: { { name: string, shut: Vector3, tuck: Vector3 } }, halves: { { name: string, axis: Vector3, open: number, at: Vector3 } }, skin: { { name: string, out: Vector3, row: number } },
	t: number, seed: number, stride: number, last: CFrame?, speed: number, way: Vector3, tidyAt: number, headAt: CFrame, heading: number,
	move: Move?, frame: number, carry: { [string]: number }, carried: number, tall: boolean, tallAt: number, ups: { [string]: number },
}

-- ends of the legs and where they stand: studs beside and behind the trunk's joint (the model: tips from its skin)
local FEET: { [string]: { tip: Vector3, right: Vector3?, wide: number, back: number, rank: number } } = {
	Spare2 = { tip = Vector3.new(2.0, 1.64, -0.05), right = Vector3.new(2.18, 1.72, -0.05), wide = 2.4, back = -1.35, rank = 0 },
	Spare1 = { tip = Vector3.new(1.75, 0.52, -0.05), right = Vector3.new(1.91, 0.64, -0.05), wide = 2.3, back = -0.1, rank = 1 },
	Grip1 = { tip = Vector3.new(0.18, -0.07, -0.7), wide = 2.95, back = 0.9, rank = 2 },
	Grip2 = { tip = Vector3.new(0.3, -0.42, -0.7), wide = 3.05, back = 1.9, rank = 3 },
	Grip3 = { tip = Vector3.new(0.16, -0.85, -0.7), wide = 2.95, back = 2.9, rank = 4 },
	Grip4 = { tip = Vector3.new(0.52, -2.19, -0.72), wide = 2.5, back = 4.1, rank = 5 },
}
-- the long arms of a crawling one: elbows out, tips on the ground ahead of the head, feeling the way. Directions in the root's axes, +X side.
local FEEL = {
	Vector3.new(0.85, 0.35, -0.3), Vector3.new(0.86, 0.42, -0.35), Vector3.new(0.62, -0.05, -0.8), Vector3.new(0.22, -0.42, -0.9),
	Vector3.new(-0.02, -0.38, -0.93), Vector3.new(-0.14, -0.12, -1), Vector3.new(-0.18, 0.1, -1),
}

function KeeperCrawl.new(parts: { [string]: Part }, seed: number?): State
	local state: State = {
		parts = parts, motion = KM.new(parts), pose = {}, springs = {}, yaw = {}, legs = {}, arms = {}, folds = {}, halves = {}, skin = {},
		t = 0, seed = seed or 1, stride = 0, last = nil, speed = 0, way = Vector3.new(0, 0, -1), tidyAt = 0, headAt = CFrame.new(), heading = 0,
		move = nil, frame = 0, carry = {}, carried = 1, tall = false, tallAt = -10, ups = {},
	}
	for name, part in parts do
		local row = string.match(name, "^Swell(%d)")
		local right, left = row and parts["Swell" .. row .. "Right"], row and parts["Swell" .. row .. "Left"]
		if row and right and left and not string.match(name, "Under$") then
			-- up and out, away from the belly
			local out = part.pivot - (right.pivot + left.pivot) / 2
			table.insert(state.skin, { name = name, out = (out.Unit * 0.6 + Vector3.new(0, 0, 1)).Unit, row = tonumber(row) :: number })
		end
		if part.shut then table.insert(state.folds, { name = name, shut = part.shut, tuck = Vector3.new(0, (CFG.Tuck :: any)[string.match(name, "%a+$")] or 0, 0) }) end
		if part.axis and part.open then table.insert(state.halves, { name = name, axis = part.axis.Unit, open = part.open, at = if part.at then part.at - part.pivot else Vector3.zero }) end
		local kind, side = string.match(name, "^(%a+%d)(%a+)$")
		local feet = kind and FEET[kind]
		if kind and feet and (side == "Left" or side == "Right") then
			local s = if part.pivot.X > 0 then 1 else -1
			local far = parts[name .. "Tip"]
			local tip = if s < 0 and feet.right then feet.right else feet.tip
			table.insert(state.legs, {
				near = name, far = if far then name .. "Tip" else nil, parent = part.parent :: string, side = s, rank = feet.rank,
				hip = part.pivot, knee = if far then far.pivot else nil, tip = Vector3.new(tip.X * s, tip.Y, tip.Z),
				spot = Vector3.new(feet.wide * s, 0, CFG.Middle + feet.back), foot = nil, from = Vector3.new(), since = 1, long = 0.2, up = false,
				stays = part.parent == "Tail",
			})
		end
	end
	table.sort(state.halves, function(a, b) return a.name < b.name end)
	table.sort(state.legs, function(a, b) return a.near < b.near end)
	for _, side in { "Right", "Left" } do
		local names, rest, long = {}, {}, {}
		for k = 1, #FEEL do
			local part, after = parts["Arm" .. side .. k], parts["Arm" .. side .. (k + 1)]
			if not part then break end
			names[k] = "Arm" .. side .. k
			local bone = if after then after.pivot - part.pivot else (part.centre - part.pivot) * 2
			rest[k], long[k] = bone.Unit, bone.Magnitude
		end
		if #names > 0 then table.insert(state.arms, { names = names, rest = rest, long = long, side = if parts[names[1]].pivot.X > 0 then 1 else -1, foot = nil, from = Vector3.new(), since = 0, step = 0.2, up = false, blow = nil, frame = 0, ways = {}, was = {}, line = {}, over = 1 }) end
	end
	return state
end

local function soft(state: State, key: string, goal: number, speed: number, dt: number): number
	local s = state.springs[key]
	if not s then s = { x = goal, v = 0 } state.springs[key] = s end
	return MM.follow(s, goal, speed, dt)
end

-- How far each part of its spine is up, 0 to 1. Cut short, it turns round where it is.
local function rise(state: State, tall: boolean, dt: number)
	if tall ~= state.tall then state.tall, state.tallAt = tall, state.t end
	local since = state.t - state.tallAt
	for _, name in SPINE do
		local late = ((if tall then CFG.RiseLater else CFG.SinkLater) :: any)[name]
		if since > late then state.ups[name] = math.clamp((state.ups[name] or 0) + (if tall then dt / CFG.Rise else -dt / CFG.Sink), 0, 1) end
	end
end

local function shortest(a: number): number
	return (a + pi) % (2 * pi) - pi
end

-- Two bones from a joint to a foot, the knee up and out. Returns how each has turned, in the root's axes.
local function bend(leg: Leg, from: Vector3, to: Vector3, held: CFrame): (CFrame, CFrame)
	local knee = leg.knee :: Vector3
	local upper, lower = knee - leg.hip, leg.tip - knee
	local l1, l2 = upper.Magnitude, lower.Magnitude
	local way = to - from
	local far = math.clamp(way.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.02)
	local u = way.Unit
	local out = Vector3.new(0.35 * leg.side, 1, 0)
	out = (out - u * out:Dot(u)).Unit
	local along = (l1 * l1 + far * far - l2 * l2) / (2 * far)
	local at = u * along + out * math.sqrt(math.max(l1 * l1 - along * along, 0))
	local first = MM.align(held * upper.Unit, at.Unit) * held
	return first, MM.align(first * lower.Unit, (u * far - at).Unit) * first
end

local function walk(state: State, dt: number, input: Input, world: { [string]: CFrame }, raise: number, gather: number)
	local parts, pose = state.parts, state.pose
	local ground = input.root * CFrame.new(0, -CFG.Hip, 0)
	local moving = state.speed > 0.3
	local rate = state.speed / CFG.Cycle
	for _, leg in state.legs do
		local lead = if moving then state.way * math.min(CFG.Lead, state.speed * 0.35) else Vector3.new()
		local hipFrame = world[leg.parent]
		local held = hipFrame.Rotation
		local from = hipFrame * (leg.hip - parts[leg.parent].pivot)
		if raise < 0.01 or not leg.back then leg.back = from.Z end
		local drawn = if leg.stays then from.Z - (leg.back :: number) else 0 -- the tail is drawn in as it goes up, and its feet with it
		local spot = ground * (leg.spot + lead + Vector3.new(0, 0, drawn))
		local foot = leg.foot or spot
		-- a wave from the last pair to the first; left and right take turns
		local phase = (state.stride + leg.rank * CFG.Wave + (if leg.side > 0 then 0.5 else 0)) % 1
		if leg.up then
			leg.since += dt
			local u = math.min(leg.since / leg.long, 1)
			foot = leg.from:Lerp(spot, MM.smooth(u)) + Vector3.new(0, CFG.StepHigh * sin(pi * u), 0)
			if u >= 1 then leg.up = false foot = spot end
		else
			local off = (foot - spot).Magnitude
			local due = moving and phase < CFG.Swing and off > 0.25 or off > (if raise > 0.01 then 0.6 else 1.35)
			if not due and not moving and off > CFG.Loose and state.t > state.tidyAt then due = true state.tidyAt = state.t + CFG.Tidy end
			if due then
				leg.up, leg.since, leg.from = true, 0, foot
				leg.long = math.clamp(if moving then CFG.Swing * 0.9 / rate else 0.26, CFG.StepLeast, CFG.StepMost)
			end
		end
		leg.foot = foot
		local to = input.root:PointToObjectSpace(foot)
		-- the front legs leave the ground and spread where they would hold on to a sleeper
		local off = if leg.stays then 0 else MM.between(raise, 0.08, 0.9)
		if off > 0 then
			to = to:Lerp(from + held * (leg.tip + Vector3.new((CFG.Spread + gather) * leg.side, 0, 0) - leg.hip), off)
			to = Vector3.new(to.X, math.max(to.Y, 0.1 * off - CFG.Hip), to.Z)
		end
		if leg.far then
			local first, second = bend(leg, from, to, held)
			pose[leg.near], pose[leg.far] = held:Inverse() * first, first:Inverse() * second
		else
			local rest = leg.tip - leg.hip
			local want = held:Inverse() * (to - from)
			local slide = math.clamp(want.Magnitude - rest.Magnitude, -CFG.Slide, CFG.Slide)
			pose[leg.near] = MM.align(rest.Unit, want.Unit) + want.Unit * slide
		end
	end
end

-- The arms that strike; each goes on by itself until it has settled, whatever the body does next.
local function strike(state: State, dt: number, move: Move?, frame: number, world: { [string]: CFrame })
	local pose, trunk = state.pose, world.Trunk
	local lead = CFrame.new():Lerp(trunk.Rotation, CFG.Along)
	for _, arm in state.arms do
		if move and (move.arm == 0 or move.arm == arm.side) then
			if arm.blow ~= move or frame < arm.frame then
				arm.over = if arm.blow then 0 else 1 -- it was still busy: it takes over from where the arm is
				for k, way in arm.ways do arm.was[k] = way end
				arm.blow = move
			end
			arm.frame = frame
		elseif arm.blow then
			arm.frame += dt * 60
			if arm.frame >= arm.blow.frames then arm.blow = nil end
		end
		local blow = arm.blow
		if not blow then continue end
		arm.over = math.min(1, arm.over + dt / CFG.Carry)
		local over = MM.smooth(arm.over)
		local count = #arm.names
		local shakes = CFG.Tremble * MM.between(arm.frame, 0.35 * blow.strike, blow.strike) * (1 - MM.between(arm.frame, blow.strike + 4, blow.strike + 14))
		local before = trunk.Rotation
		for k, name in arm.names do
			before *= pose[name].Rotation
			local idle = lead:Inverse() * (before * arm.rest[k])
			local way = FLOW.way(blow.keys, SHAPES, Vector3.new(idle.X * arm.side, idle.Y, idle.Z), arm.frame - CFG.Whip * (k - 1), k)
			if over < 1 then way = arm.was[k]:Lerp(way, over).Unit end
			arm.ways[k] = way
			local size = shakes * (k / count) ^ 2
			arm.line[k] = lead * (CFrame.Angles(rad(size * sin(state.t * 47 - k)), 0, rad(size * sin(state.t * 38 - 1.3 * k))) * Vector3.new(way.X * arm.side, way.Y, way.Z))
		end
		local busy = MM.between(arm.frame, 0, 12) * (1 - MM.between(arm.frame, blow.frames - 16, blow.frames - 2))
		local shoulder = trunk * (state.parts[arm.names[1]].pivot - state.parts.Trunk.pivot)
		FLOW.above(arm.line, arm.long, shoulder.Y, CFG.Floor - CFG.Hip - 3 * (1 - busy))
		before = trunk.Rotation
		for k, name in arm.names do
			local now = MM.align(before * arm.rest[k], arm.line[k]) * before
			pose[name] = before:Inverse() * now + pose[name].Position
			before = now
		end
	end
end

function KeeperCrawl.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t, parts, pose = state.t, state.parts, state.pose
	local root = input.root
	-- the attack: once the next one begins, the body takes over from where it is
	local move = input.move and MOVES[input.move] or nil
	local frame = input.frame or 0
	if move ~= state.move or (move and frame < state.frame) then state.carried = 0 for key, value in state.springs do if string.match(key, "^flow") then state.carry[key] = value.x end end end
	state.move, state.frame = move, frame
	state.carried = math.min(1, state.carried + dt / CFG.Carry)
	local hands = 1 - MM.smooth(state.carried)
	local function flow(key: string, late: number, column: number): number
		local now = if move then FLOW.at(move.body, frame - late, column) * (if column == 3 then move.turn else 1) else 0
		now += ((state.carry[key] or 0) - now) * hands
		local s = state.springs[key]
		if not s then s = { x = 0, v = 0 } state.springs[key] = s end
		s.x = now
		return now
	end
	local flare = if move then MM.swell(frame, 4, move.strike, move.hit[2], move.next + 10) else 0

	-- how it goes
	local last = state.last or root
	state.last = root
	local gone = last:PointToObjectSpace(root.Position) / math.max(dt, 1e-4)
	local jumped = gone.Magnitude > 60
	local speed = if jumped then 0 else gone.Magnitude
	state.heading += shortest(math.atan2(-root.LookVector.X, -root.LookVector.Z) - state.heading)
	local turned = shortest(math.atan2(-last.LookVector.X, -last.LookVector.Z) - state.heading) / math.max(dt, 1e-4)
	state.speed = soft(state, "speed", speed + 1.6 * math.abs(turned), 14, dt)
	if speed > 0.1 then state.way = gone.Unit end
	state.stride += state.speed * dt / CFG.Cycle
	local run = math.clamp(state.speed / 5, 0, 1)

	-- plates, eyes and the arms at rest come from the motion on a sleeper
	local head = parts.Head
	local look: Vector3? = nil
	if input.look and head then look = head.pivot + state.headAt:PointToObjectSpace(root:PointToObjectSpace(input.look)) end
	local wind = if move then FLOW.drawn(frame, 0, move.strike, move.hit[2]) else 0
	local from, extra = KM.update(state.motion, dt, { mode = "fighting", look = look, flare = flare, wind = wind, hurt = input.hurt })
	for name, cf in from do pose[name] = cf end
	-- its head is a shut shell; only as a strike builds up do the two halves part, and after it they shut again
	local gape = 0
	if move then
		local S = CFG.Shell
		local snap = move.strike * S.At
		local since = (frame - snap - S.Snap) / 60 -- it stands open
		gape = S.Slow * MM.between(frame, 0, snap) + (1 - S.Slow) * MM.between(frame, snap, snap + S.Snap)
		if since > 0 then gape += S.Quiver * math.exp(-4 * since / S.Still) * sin(2 * pi * S.Often * since) end
		gape *= 1 - MM.between(frame, move.strike, move.hit[1])
	end
	for i, half in state.halves do
		local open = soft(state, half.name, gape, CFG.HalfQuick / (1 + (i - 1) * CFG.HalfLater * CFG.HalfQuick), dt)
		pose[half.name] = CFrame.new(half.at) * CFrame.fromAxisAngle(half.axis, rad(half.open * open)) * CFrame.new(-half.at)
	end
	local low = 1 - MM.smooth(state.ups.Head or 0)
	for _, fold in state.folds do pose[fold.name] = CFrame.new(fold.shut * (1 - CFG.Part * gape) + fold.tuck * low) end

	-- lying low: each part of the spine by its own angle against the ground; to the sides they follow the head one after the other
	local breath = sin(t * 2 * pi / CFG.Breath)
	local near, aside = 0, 0
	if input.look then
		local to = root:PointToObjectSpace(input.look)
		if to.Magnitude < CFG.Notice then
			near = 1
			aside = math.clamp(math.atan2(-to.X, -to.Z), -0.9, 0.9)
		end
	end
	near = soft(state, "near", near, 6, dt)
	aside = soft(state, "aside", aside * (1 - 0.6 * run), 5, dt)
	local quest = (1 - near) * (1 - run) -- alone and still: the head feels about, slowly
	local lie: { [string]: CFrame } = {}
	rise(state, input.up == true or input.move ~= nil, dt)
	local press = if state.tall then MM.swell(t - state.tallAt, 0, CFG.Press, CFG.Press, 2.2 * CFG.Press) * (1 - (state.ups.Trunk or 0)) else 0 -- before it goes up it makes itself flat
	local brake = CFG.Brake * (soft(state, "late", run, 7, dt) - run)
	for _, name in SPINE do
		local s = state.yaw[name]
		if not s then s = { x = state.heading, v = 0 } state.yaw[name] = s end
		if jumped then s.x, s.v = state.heading, 0 end
		-- angles go round: keep both on the same turn
		local lag = shortest(MM.follow(s, s.x + shortest(state.heading - s.x), (CFG.Follow :: any)[name], dt) - state.heading)
		local most = rad((CFG.BendMost :: any)[name])
		local ahead = if name == "Head" or name == "Crown" or name == "Neck" then -1 else 1 -- the front leads into the turn, the back trails
		lag = math.clamp(lag * ahead, -most, most)
		local place = if name == "Head" then 0 elseif name == "Crown" then 1 elseif name == "Neck" then 2 elseif name == "Trunk" then 3 elseif name == "Tail" then 4.4 else 5.6
		local swing = rad(if place > 4 then CFG.SnakeTail else CFG.Snake) * run * sin(state.stride * 2 * pi - place * 0.9) * (0.35 + 0.22 * math.abs(place - 3))
		local share = if name == "Head" then 0.9 elseif name == "Crown" then 0.65 elseif name == "Neck" then 0.3 else 0
		local side = lag + swing + share * (aside * near + 0.32 * quest * sin(t * 0.62 + 0.4 * sin(t * 0.37)))
		local lift = (CFG.Lie :: any)[name]
		local rise = if name == "Head" then 1 elseif name == "Crown" or name == "Neck" then 0.3 else 0
		lift += rise * (CFG.Stare * near + 2 * quest * sin(t * 0.8 + 1) + 1.5 * breath)
		lift += (CFG.Ripple :: any)[name] * run * sin(state.stride * 2 * pi + place)
		if name == "Head" then lift += CFG.Peer * near * (1 - 0.6 * run) end
		if rise > 0 then lift += rise * CFG.PressHead * press end
		if name == "TailEnd" then lift -= 5 * sin(t * 0.7) * (1 - run) end
		local rock = rad(2.2) * run * sin(state.stride * 2 * pi - place * 0.5)
		lie[name] = CFrame.Angles(0, side, 0) * CFrame.Angles(rad(lift), 0, rock)
	end
	local high = CFG.Low + CFG.Walk * run + CFG.Heave * breath + 0.05 * run * sin(state.stride * 4 * pi) - CFG.PressDown * press

	local ups: { [string]: number } = {}
	for _, name in SPINE do ups[name] = MM.smooth(state.ups[name] or 0) end
	local raise = ups.Trunk
	local trunk = parts.Trunk
	local rears = CFG.Rear :: any
	local lieAt = Vector3.new(trunk.pivot.X, high - CFG.Hip, CFG.Middle + CFG.PressBack * press - brake)
	local upAt = trunk.pivot + from.Trunk.Position - Vector3.new(0, CFG.Lower, CFG.Ahead)
	local drawn, lifted = flow("flowTrunk", CFG.Late.Trunk, 2), flow("flowUp", CFG.Late.Trunk, 4)
	upAt += Vector3.new(0, lifted * (if lifted > 0 then CFG.Up else CFG.Down) - 0.2 * math.max(0, -drawn), if drawn > 0 then CFG.Back * drawn else CFG.Lunge * drawn)
	local sways = soft(state, "sways", if move and frame < move.next then 0 else 1, 4, dt)
	local at = lieAt:Lerp(upAt, raise) + Vector3.new(0, 0.35 * sin(pi * raise), 0.5 * sin(pi * raise)) -- it draws back as it goes up
	local world: { [string]: CFrame } = {}
	local after = if move then 1 - MM.between(frame, move.next, move.next + 20) else 0
	local struck = soft(state, "struck", if move then MM.between(frame, 0.4 * move.strike, 0.8 * move.strike) * after else 0, CFG.GapQuick, dt) -- ready while its head is still far back
	local turns = soft(state, "turns", if move and move.aside then move.aside * MM.between(frame, move.strike, move.hit[1]) * after else 0, CFG.GapQuick, dt)
	local curls = soft(state, "curls", if move and move.curls then MM.between(frame, move.strike, move.hit[1]) * (1 - MM.between(frame, move.hit[2] + 6, move.next + 14)) else 0, CFG.CurlQuick, dt)
	local comes = soft(state, "comes", if move then move.comes or 0 else 0, CFG.GapQuick, dt)
	local gap = soft(state, "gap", if move then move.gap or CFG.Gap else CFG.Gap, CFG.GapQuick, dt)
	for _, name in SPINE do
		local part = parts[name]
		local up = if name == "Trunk" then nil else part.parent
		local low = if up then lie[up]:Inverse() * lie[name] else lie[name]
		local tall = (if name == "Head" then CFrame.Angles(0, rad(extra.N[2] + 0), 0) else from[name].Rotation) * CFrame.Angles(rad(rears[name] or 0), 0, 0)
		local late = (CFG.Late :: any)[name]
		local goes = flow("flow" .. name, late, 2)
		local lean = if goes > 0 then (CFG.Draw :: any)[name] * goes else -(CFG.Throw :: any)[name] * goes
		local curl = (CFG.Curl :: any)[name]
		if curl then lean += (curl - lean) * curls end
		local wind = (CFG.Wind :: any)[name] * flow("flowSide" .. name, late, 3)
		local weave = (CFG.Weave :: any)[name] * sways
		tall *= CFrame.Angles(rad(lean + 0.4 * weave * sin(2 * t * 2 * pi / CFG.WeaveTime - (CFG.Late :: any)[name] * 0.3)), rad(wind), rad(weave * sin(t * 2 * pi / CFG.WeaveTime - (CFG.Late :: any)[name] * 0.3)))
		if (CFG.Aside :: any)[name] then tall = CFrame.Angles(0, rad(turns * (CFG.Aside :: any)[name]), 0) * tall end
		local now = low:Lerp(tall, ups[name])
		if up then
			pose[name] = now
			world[name] = world[up] * CFrame.new(part.pivot - parts[up].pivot) * now
		else
			pose[name] = now + (at - part.pivot)
			world[name] = now + at
		end
	end
	if struck > 0.001 and input.near then -- all of it is held back as far as its head would come too near; the arms are long enough
		local ahead = -math.min((world.Head * CFG.Face[1]).Z, (world.Head * CFG.Face[2]).Z)
		local slides = comes * math.clamp(-drawn, 0, 1)
		local over = ahead + slides - (input.near - gap)
		local held = (math.min(CFG.GapEase * math.log(1 + math.exp(math.min(over / CFG.GapEase, 40))), CFG.HoldBack) - slides) * struck * raise
		pose.Trunk += Vector3.new(0, 0, held)
		for name, at in world do world[name] = at + Vector3.new(0, 0, held) end
	end
	state.headAt = world.Head

	walk(state, dt, input, world, raise, CFG.Gather * drawn)
	for _, s in state.skin do -- the plates rise and sink with the skin under them, row after row
		pose[s.name] = from[s.name] + s.out * (CFG.Plates * run * (0.5 + 0.5 * sin(state.stride * 2 * pi + 1 + (7 - s.row) * 0.75)))
	end

	-- the long arms: on its way they reach out, come down and pull; at rest they feel the ground; in an attack they do what they do on a sleeper
	local moving = state.speed > 0.5 and raise < 0.4
	local off = if state.tall then ups.Crown else ups.Head * raise -- they feel the ground until the neck is up, and reach out for it before the body comes down
	local pulls = soft(state, "pulls", if moving then 1 else 0, 9, dt)
	local P = CFG.Pull
	for index, arm in state.arms do
		local before = world.Trunk.Rotation
		local joint = world.Trunk * (parts[arm.names[1]].pivot - trunk.pivot)
		local upper, lower = Vector3.new(), Vector3.new()
		for k in arm.names do
			local d = FEEL[k]
			local way = Vector3.new(d.X * arm.side, d.Y, d.Z).Unit * arm.long[k]
			if k <= 3 then upper += way else lower += way end
		end
		local ground = root * CFrame.new(0, CFG.Floor - CFG.Hip, 0)
		local spot = ground * (Vector3.new(joint.X + P.Wide * arm.side, 0, joint.Z - P.Ahead) + state.way * P.Lead)
		local foot = arm.foot or spot
		if arm.up then
			arm.since += dt
			local u = math.min(arm.since / arm.step, 1)
			foot = arm.from:Lerp(spot, MM.smooth(u)) + Vector3.new(0, P.High * sin(pi * u), 0)
			if u >= 1 then arm.up = false foot = spot end
		elseif moving and (((state.stride + (if arm.side > 0 then 0.5 else 0) - CFG.Wave) % 1 < P.Swing and (foot - spot).Magnitude > 0.5) or (foot - spot).Magnitude > P.Most) then
			arm.up, arm.since, arm.from = true, 0, foot
			arm.step = math.clamp(P.Swing * 0.9 * CFG.Cycle / state.speed, CFG.StepLeast, CFG.StepMost)
		end
		local tap = MM.pulse((t * 0.55 + 0.5 * index) % 1.6, 0.25, 0.5) * (1 - pulls)
		if not moving and not arm.up then -- at rest the tip feels the ground ahead, to and fro, and taps it
			local feels = ground * Vector3.new(joint.X + (P.Wide + 0.5 * sin(t * 0.7 + index * 2)) * arm.side - 1.2 * near * sin(aside), 0.5 * tap, joint.Z - P.Feel - 0.35 * sin(t * 0.9 + index * 3))
			foot = foot:Lerp(feels, 1 - math.exp(-P.Calm * dt))
		end
		arm.foot = foot
		local to = root:PointToObjectSpace(foot) - joint
		local l1, l2 = upper.Magnitude, lower.Magnitude
		local far = math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.3, l1 + l2 - 0.02)
		local u = to.Unit
		local out = Vector3.new(1.5 * arm.side, 0.9, -0.3)
		out = (out - u * out:Dot(u)).Unit
		local along = (l1 * l1 + far * far - l2 * l2) / (2 * far)
		local elbow = u * along + out * math.sqrt(math.max(l1 * l1 - along * along, 0))
		local first, second = MM.align(upper.Unit, elbow.Unit), MM.align(lower.Unit, (u * far - elbow).Unit)
		for k, name in arm.names do
			local d = FEEL[k]
			local wave = CFrame.Angles(rad((1 + 0.9 * k) * 0.35 * (1 - 0.8 * pulls) * sin(t * 1.1 + index * pi - k * 0.5)),
				rad(arm.side * (2 + k) * (0.6 * (1 - pulls) * sin(t * 0.7 + index * 2 - k * 0.45)) - 0.25 * math.deg(aside) * near), 0)
			local way = wave * Vector3.new(d.X * arm.side, d.Y, d.Z).Unit
			way = (if k <= 3 then first else second) * way
			local now = MM.align(before * arm.rest[k], way) * before
			local own = before:Inverse() * now
			if off > 0 then own = own:Lerp(from[name], off) now = before * own.Rotation end
			local ends = joint + own.Position + now * (arm.rest[k] * arm.long[k])
			local under = CFG.Floor - CFG.Hip - ends.Y
			if under > 0 then -- it lies on the ground, forward, instead of in it
				now = MM.align((ends - joint).Unit, (ends + Vector3.new(0, under, -under) - joint).Unit) * now
				own = before:Inverse() * now
				ends = joint + now * (arm.rest[k] * arm.long[k])
			end
			pose[name] = own
			before, joint = now, ends
		end
	end
	strike(state, dt, move, frame, world)
	return pose, extra
end

return KeeperCrawl
