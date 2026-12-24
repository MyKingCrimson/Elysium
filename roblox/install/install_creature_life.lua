-- Elysium: CreatureLife installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[CreatureLifeInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.MotionMath', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: small tools for creatures that are moved by code: easing, soft following, turns, and a limb of two parts that reaches a point.
-- Dependencies: none.
-- Public: smooth, between, swell, pulse, chance, follow, align, limb, bend (see each).

local MotionMath = {}

export type Spring = { x: number, v: number }

-- 0 to 1 without a jerk: speed and acceleration are nothing at both ends.
function MotionMath.smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (6 * u - 15) + 10)
end

function MotionMath.between(t: number, from: number, to: number): number
	return MotionMath.smooth((t - from) / (to - from))
end

-- Up and down again: 0 at the ends, 1 in the middle part.
function MotionMath.swell(t: number, from: number, hold: number, release: number, to: number): number
	return MotionMath.between(t, from, hold) * (1 - MotionMath.between(t, release, to))
end

-- A start: up at once, down slowly. 0 before 0 and after rise + fall.
function MotionMath.pulse(t: number, rise: number, fall: number): number
	if t <= 0 or t >= rise + fall then return 0 end
	if t < rise then return MotionMath.smooth(t / rise) end
	return 1 - MotionMath.smooth((t - rise) / fall)
end

-- The same number between 0 and 1 for the same n, every time.
function MotionMath.chance(n: number): number
	return (math.sin(n * 127.1 + 3421.4) * 43758.5453) % 1
end

-- A value that follows another softly: it never starts, stops or turns round at once.
function MotionMath.follow(s: Spring, goal: number, speed: number, dt: number): number
	local off, fade = s.x - goal, math.exp(-speed * dt)
	local push = (s.v + speed * off) * dt
	s.v = (s.v - speed * push) * fade
	s.x = goal + (off + push) * fade
	return s.x
end

-- The shortest turn that brings direction a onto direction b.
function MotionMath.align(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local size = axis.Magnitude
	if size < 1e-6 then return CFrame.new() end
	return CFrame.fromAxisAngle(axis / size, math.atan2(size, a:Dot(b)))
end

-- A frame with x along `way`, and the bend in its xy plane.
local function plane(way: Vector3, bend: Vector3): CFrame
	local x = way.Unit
	local z = x:Cross(bend).Unit
	return CFrame.fromMatrix(Vector3.new(), x, z:Cross(x), z)
end

export type Limb = { upper: Vector3, lower: Vector3, l1: number, l2: number, back: CFrame }

-- What stays the same of a limb a-b-c (points, at rest), for `bend`: made once.
function MotionMath.limb(a: Vector3, b: Vector3, c: Vector3): Limb
	local upper, lower = b - a, c - b
	return { upper = upper, lower = lower, l1 = upper.Magnitude, l2 = lower.Magnitude, back = plane(c - a, upper):Inverse() }
end

-- A limb whose first joint is now at `from` and whose end must be at `to`. `held` is how its parent has turned
-- (it carries the bend along), `roll` swings the bend round the straight line from end to end. Returns how each part turns from rest.
function MotionMath.bend(limb: Limb, from: Vector3, to: Vector3, held: CFrame, roll: number): (CFrame, CFrame)
	local upper, l1, l2 = limb.upper, limb.l1, limb.l2
	local way = to - from
	local far = math.clamp(way.Magnitude, math.abs(l1 - l2) + 0.01, l1 + l2 - 0.01) -- out of reach: as far as it goes
	local unit = way.Unit
	local bend = held:VectorToWorldSpace(upper)
	if roll ~= 0 then bend = CFrame.fromAxisAngle(unit, roll) * bend end
	local now = plane(way, bend)
	local along = (l1 * l1 + far * far - l2 * l2) / (2 * far)
	local knee = now * Vector3.new(along, math.sqrt(math.max(l1 * l1 - along * along, 0)), 0)
	local carried = now * limb.back
	local first = MotionMath.align((carried * upper).Unit, knee.Unit) * carried
	local second = MotionMath.align((carried * limb.lower).Unit, (unit * far - knee).Unit) * carried
	return first, second
end

return MotionMath
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeFlow', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: attacks of creatures moved by code as one flowing line: they build up without ever standing still, whip through, swing past and settle. Maths only.
-- Dependencies: none.
-- Public: StrikeFlow.between(p0, p1, p2, p3, h0, h1, h2, u) -> number; at(keys, frame, column) -> number; build(u), drawn(frame, from, strike, hit) -> 0 to 1; way(keys, shapes, idle, frame, piece) -> Vector3; shape(list) -> Shape; above(line, long, from, floor).
--
-- keys: rows sorted by frame. Between them runs one curve without corners that never goes past a key by itself: to overshoot, write a key for it.
-- A limb plays its keys piece by piece, each a little later than the one before: that is what makes it a whip.
local StrikeFlow = {}

export type Shape = { Vector3 }
export type ArmKey = { at: number, to: string? } -- to: a shape; nil: wherever the limb would be without an attack

-- How steep the curve is at a key, from the slopes before and after it over `h0` and `h1` frames.
local function steep(d0: number, d1: number, h0: number, h1: number): number
	if d0 * d1 <= 0 then return 0 end -- it turns round here
	local a, b = 2 * h1 + h0, h1 + 2 * h0
	return (a + b) / (a / d0 + b / d1)
end

-- From p1 to p2, on the way from p0 and to p3; h0, h1, h2: the frames between them; u: 0 to 1 between the middle two.
function StrikeFlow.between(p0: number, p1: number, p2: number, p3: number, h0: number, h1: number, h2: number, u: number): number
	local d = (p2 - p1) / h1
	local into = if h0 > 0 then steep((p1 - p0) / h0, d, h0, h1) else 0
	local out = if h2 > 0 then steep(d, (p3 - p2) / h2, h1, h2) else 0
	local v = u * u * (3 - 2 * u)
	return p1 + (p2 - p1) * v + h1 * u * (1 - u) * (into * (1 - u) - out * u)
end

-- How far a wind-up is, u from 0 to 1: soon under way, then slower and slower, and never still before the end.
function StrikeFlow.build(u: number): number
	return 1 - (1 - math.clamp(u, 0, 1) ^ 1.4) ^ 1.5
end

-- The same from frame to frame, and gone again with the strike: `from` it starts, at `strike` it is full, at `hit` over.
function StrikeFlow.drawn(frame: number, from: number, strike: number, hit: number): number
	local u = math.clamp((frame - strike) / (hit - strike), 0, 1)
	return StrikeFlow.build((frame - from) / (strike - from)) * (1 - u * u * (3 - 2 * u))
end

-- A column of numbers in the keys ({ frame, a, b, ... }) at a frame.
function StrikeFlow.at(keys: { { number } }, frame: number, column: number): number
	local last = #keys
	if frame <= keys[1][1] then return keys[1][column] end
	if frame >= keys[last][1] then return keys[last][column] end
	local i = 1
	while frame >= keys[i + 1][1] do i += 1 end
	local a, b, c, d = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, last)]
	return StrikeFlow.between(a[column], b[column], c[column], d[column], b[1] - a[1], c[1] - b[1], d[1] - c[1], (frame - b[1]) / (c[1] - b[1]))
end

-- Where piece `k` of a limb points at a frame.
function StrikeFlow.way(keys: { ArmKey }, shapes: { [string]: Shape }, idle: Vector3, frame: number, k: number): Vector3
	local last = #keys
	if frame <= keys[1].at or frame >= keys[last].at then
		local to = if frame <= keys[1].at then keys[1].to else keys[last].to
		return if to then shapes[to][k] else idle
	end
	local i = 1
	while frame >= keys[i + 1].at do i += 1 end
	local ka, kb, kc, kd = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, last)]
	local a, b = if ka.to then shapes[ka.to][k] else idle, if kb.to then shapes[kb.to][k] else idle
	local c, d = if kc.to then shapes[kc.to][k] else idle, if kd.to then shapes[kd.to][k] else idle
	local h0, h1, h2 = kb.at - ka.at, kc.at - kb.at, kd.at - kc.at
	local u = (frame - kb.at) / h1
	return Vector3.new(StrikeFlow.between(a.X, b.X, c.X, d.X, h0, h1, h2, u), StrikeFlow.between(a.Y, b.Y, c.Y, d.Y, h0, h1, h2, u), StrikeFlow.between(a.Z, b.Z, c.Z, d.Z, h0, h1, h2, u)).Unit
end

function StrikeFlow.shape(list: { { number } }): Shape
	local out = {}
	for i, v in list do out[i] = Vector3.new(v[1], v[2], v[3]).Unit end
	return out
end

-- Keeps a limb over the ground without a corner in its way: all of it lifts, its end the most. `line`: where its pieces point; `long`: their lengths; `from`: height of its joint.
function StrikeFlow.above(line: { Vector3 }, long: { number }, from: number, floor: number)
	for _ = 1, 3 do
		local y, least, far = from, math.huge, 0
		for k, way in line do
			y += way.Y * long[k]
			far += long[k]
			least = math.min(least, y)
		end
		local under = floor + 0.25 - least
		if under < -1 then return end
		local up = math.log(1 + math.exp(5 * under)) / 5
		for k, way in line do line[k] = (way + Vector3.new(0, 1.7 * up / far * k / #line, 0)).Unit end
	end
end

return StrikeFlow
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.EyeCluster', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the eyes of a mindflayer: a small cluster that finds you one after another, and whose cold lights come on in the same order as a strike builds up. Maths only.
-- Dependencies: MotionMath.
-- Public: EyeCluster.new(parts, seed?, on?) -> state; EyeCluster.groups(parts, seed?) -> one state for each piece that carries eyes (its name: state.on);
--   EyeCluster.update(state, dt, pose, look?, wind?, lit?) writes the eyes and lights into pose.
--
-- What it needs is in the parts: `eye` (which eye a joint belongs to, 1 notices first), `most` (degrees it may turn), `looks` (where the eye looks at rest);
-- `light` (whose light it is) and `rise` (how far it slides until all of it shows). The first eye is the deepest, a chain of joints from its rim down to its floor.
-- look: whom it watches, in the axes of what the eyes sit on and from where the pivots count; nil: nobody. wind: 0 to 1, how near a strike is.
-- lit: 1, or less as they go out: the last to notice first, the deepest last.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

export type Part = { parent: string?, pivot: Vector3, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3? }

local EyeCluster = {}

local CFG = {
	Later = 0.13, -- seconds from one eye noticing you to the next
	Step = 2.5, StepMore = 0.8, -- degrees you move before an eye turns after you, and more for each later eye: they never turn all at once
	Hold = 0.16, -- seconds it looks before it turns again
	Quick = 19, Slow = 0.62, -- how fast the floor of an eye turns, and each ring above it as a share of the one below
	Wander = { 1.3, 3.1 }, WanderWide = 0.7, -- alone: seconds from one look to the next, and how far, in shares of the most
	Calm = 0.16, CalmBreath = 0.07, Breath = 5.2, -- how much of its light the first eye, or the deepest of a group, shows with nobody near; the others are dark
	Seen = 0.42, -- how much of its light an eye shows once it has found you
	Light = 9, -- how fast a light comes and goes
}

type Joint = { name: string, most: number, x: { any } }
type Eye = { n: number, joints: { Joint }, pivot: Vector3, looks: Vector3, most: number, aim: Vector3, at: number, wait: number, glow: any, light: string?, rise: Vector3 }
export type State = { on: string?, last: number, eyes: { Eye }, t: number, seed: number, seen: boolean, since: number }

-- on: only the eyes that sit on this piece.
function EyeCluster.new(parts: { [string]: Part }, seed: number?, on: string?): State
	local found: { [number]: Eye } = {}
	local function eyeOf(n: number): Eye
		local known = found[n]
		if known then return known end
		local e: Eye = { n = n, joints = {}, pivot = Vector3.new(), looks = Vector3.new(0, 0, -1), most = 0, aim = Vector3.new(0, 0, -1), at = 0, wait = 0, glow = { x = 0, v = 0 }, light = nil, rise = Vector3.new() }
		found[n] = e
		return e
	end
	for name, part in parts do
		if part.eye and part.most and part.looks then
			local e = eyeOf(part.eye)
			table.insert(e.joints, { name = name, most = part.most, x = { { x = 0, v = 0 }, { x = 0, v = 0 }, { x = 0, v = 0 } } })
			e.most += part.most
			e.looks, e.aim = part.looks.Unit, part.looks.Unit
		elseif part.light and part.rise then
			local e = eyeOf(part.light)
			e.light, e.rise = name, part.rise
		end
	end
	local state: State = { on = on, last = 0, eyes = {}, t = 0, seed = seed or 1, seen = false, since = -10 }
	for _, e in found do
		table.sort(e.joints, function(a, b) return a.name < b.name end) -- from the rim to the floor
		local first = e.joints[1] and parts[e.joints[1].name]
		if first then
			e.pivot = first.pivot
			state.last = math.max(state.last, e.n)
			if not on or first.parent == on then table.insert(state.eyes, e) end
		end
	end
	table.sort(state.eyes, function(a, b) return a.n < b.n end)
	return state
end

function EyeCluster.groups(parts: { [string]: Part }, seed: number?): { State }
	local on: { string }, list: { State } = {}, {}
	for name, part in parts do
		local up = part.parent and parts[part.parent]
		if part.eye and part.parent and up and not up.eye and not table.find(on, part.parent) then table.insert(on, part.parent) end
	end
	table.sort(on)
	for _, name in on do table.insert(list, EyeCluster.new(parts, seed, name)) end
	return list
end

-- Where an eye with nobody to look at turns next.
local function somewhere(state: State, e: Eye): Vector3
	local n = state.seed * 7 + e.n * 13 + math.floor(state.t * 10)
	local side = e.looks:Cross(Vector3.new(0, 1, 0)).Unit
	local around = CFrame.fromAxisAngle(e.looks, 2 * math.pi * MM.chance(n)) * side
	return CFrame.fromAxisAngle(around, math.rad(e.most * CFG.WanderWide * MM.chance(n + 0.5))) * e.looks
end

function EyeCluster.update(state: State, dt: number, pose: { [string]: CFrame }, look: Vector3?, wind: number?, lit: number?)
	state.t += dt
	local t, count = state.t, state.last
	local sees = look ~= nil
	if sees ~= state.seen then state.seen, state.since = sees, t end
	for _, e in state.eyes do
		local i = e.n
		-- it has found you, or lost you, a moment after the eye before it
		local found = sees == (t - state.since >= CFG.Later * (i - 1))
		if found and look then
			local way = (look - e.pivot).Unit
			local off = math.deg(math.acos(math.clamp(way:Dot(e.aim), -1, 1)))
			if off > CFG.Step + CFG.StepMore * (i - 1) and t - e.at > CFG.Hold then e.aim, e.at, e.wait = way, t, 0 end
		elseif t - e.at > e.wait then
			e.aim, e.at = somewhere(state, e), t
			e.wait = CFG.Wander[1] + (CFG.Wander[2] - CFG.Wander[1]) * MM.chance(state.seed + e.n + t)
		end
		local axis = e.looks:Cross(e.aim)
		local size = axis.Magnitude
		local turn = if size > 1e-5 then axis / size * math.min(math.deg(math.atan2(size, e.looks:Dot(e.aim))) / e.most, 1) else Vector3.new()
		-- the floor of the eye turns first, ring after ring follows
		local quick = CFG.Quick
		for k = #e.joints, 1, -1 do
			local j = e.joints[k]
			local now = Vector3.new(MM.follow(j.x[1], turn.X, quick, dt), MM.follow(j.x[2], turn.Y, quick, dt), MM.follow(j.x[3], turn.Z, quick, dt))
			local far = now.Magnitude
			pose[j.name] = if far > 1e-5 then CFrame.fromAxisAngle(now / far, math.rad(j.most * far)) else CFrame.new()
			quick *= CFG.Slow
		end
		if e.light then
			local calm = if i == 1 or #e.joints > 1 then CFG.Calm + CFG.CalmBreath * math.sin(t * 2 * math.pi / CFG.Breath) else 0
			local glow = if found then CFG.Seen else calm
			glow += (1 - glow) * MM.smooth(((wind or 0) * (count + 1) - (i - 1)) / 2)
			glow *= math.clamp((lit or 1) * count - (i - 1), 0, 1)
			pose[e.light] = CFrame.new(e.rise * MM.follow(e.glow, glow, CFG.Light, dt))
		end
	end
end

return EyeCluster
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.ClingerMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the Clinger moves: resting, skittering, noticing, leaping, holding on, feeding, rolling up. Maths only.
-- Dependencies: MotionMath, StrikeFlow, EyeCluster.
-- Public: ClingerMotion.new(parts, seed, fed) -> state; update(state, dt, input) -> pose, ball, fed; leap(from, to, t) -> root; fall(from, to, u) -> root; onBack(chest, hips) -> root, ground; carry(state, was, now); Leap.
--
-- parts: name -> { parent, pivot, centre and what EyeCluster needs }, studs from the spot under its middle, forward -Z, up away from what it sits on.
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's Transform.
-- ball: 0 while the unrolled body shows; above 0 the rolled one shows instead, this many times its size.
-- fed: 0 while the thin body or ball shows; above 0 the fed ones show instead, 1 once the ball has swollen (it then lies Radius.Fed - Radius.Thin higher).
-- Its feet stay where they are on whatever it stands on (`on`), and its three body parts lie along the surface (`ground`), round corners too.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local EYES = require(script.Parent:WaitForChild("EyeCluster")) :: any

export type Part = { parent: string?, pivot: Vector3, centre: Vector3 }
export type Ground = (ahead: number) -> CFrame -- the surface so many studs ahead of its middle, in the axes of the root
export type Input = {
	root: CFrame, -- where it is
	on: CFrame?, -- what it stands on, if that moves (a chest)
	ground: Ground?, -- nil: flat
	mode: string?, -- nil: at rest or on its way | "alert" | "leaping" | "holding" | "feeding"
	since: number?, -- seconds since the leap began
	look: Vector3?, -- whom it noticed, in its own axes
	head: CFrame?, -- the head it feeds on, in its own axes: the feelers lie on the back of it
	curl: boolean?, -- it rolls up
	spin: number?, -- radians the ball has rolled
	fed: boolean?, -- it has fed: the next time it rolls up, the fed ball takes over at once and swells on its way down
	breath: number?, -- 0 to 1: the sleeper's breath; its own follows a beat later
}

local ClingerMotion = {}

local CFG = {
	Breath = 3.4, BreathHigh = 0.035, Later = 0.7, -- seconds a breath, studs the back rises, seconds behind the sleeper's
	Low = -0.045, Grip = -0.085, Walk = 0.035, -- studs its body lies lower at rest, lower still as it holds on (its belly touches), and higher on its way
	Cycle = 1.0, Swing = 0.4, StepHigh = 0.13, Least = 0.075, -- studs in which every leg steps once, the share of it a leg is up, studs up, and never quicker than so many seconds
	Wave = 0.2, -- of a cycle from one leg to the next: the steps run along the body in a wave
	Lead = 0.17, -- studs a foot comes down ahead of its spot at most
	Loose = 0.07, Tidy = 0.12, -- standing: a foot farther than this from its spot is set right, one after another so many seconds apart
	FootWide = 0.86, FootLong = 1.12, -- where the feet stand: studs from the middle line, and the spacing of the hips times this
	Bend = 0.16, BendMax = 0.42, -- radians the front turns into a curve for each radian a second, the tail the other way
	Roll = 0.035, -- radians it rocks as it runs
	Feel = { 0.9, 2.6 }, -- seconds between two touches of a feeler
	FedFeet = { 1.05, 1.15, 1.14, 1.02, 0.89 }, -- studs from the middle line to each foot of the fed body, back to front
	Wobble = { 17, 3.2, 0.016 }, -- the fed body's soft rolls: swings (radians a second), how fast they die down, studs for each stud a second it speeds up or stops
	Swell = 0.45, -- seconds in which the ball swells from the thin one's size to its own
	Curl = 0.2, Uncurl = 0.75, -- seconds
	CurlTurn = 1.95, -- radians the front and the tail turn under
	Ball = 0.78, BallFrom = 1.32, -- the ball takes over at this share of the curl, so many times its size, and draws tight
	Short = 0.17, Long = 0.13, -- studs nose and tail each draw in before a leap, and reach out in the air
	Spring = { 0.3, 0.4, 0.17 }, Back = 0.2, Tremble = 0.06, -- radians nose and tail are drawn under before a leap, studs the back rises with it: bent like a spring; studs it leans back; radians its tail trembles
	Bow = { 0.72, 0.85 }, -- radians nose and tail bend back in the air, belly first
	Slap = { 0.5, 0.75, 0.13, 0.1 }, -- radians the middle and the tail still stand off as the front takes hold, seconds the middle takes to come down, and the tail after it
	Close = 0.26, Whip = { 0.55, 8, 21 }, -- seconds from the first legs taking hold to the last; radians the feelers whip on, how fast that dies down, swings
	Press = 2.6, -- seconds from one press of the feelers to the next as it feeds
}
-- seconds: it has turned to its aim, has shrunk down lower and lower until it springs, flies, and settles
ClingerMotion.Leap = { Aim = 0.26, Spring = 0.66, Land = 1.1, Settled = 1.46, High = 1.1 }
ClingerMotion.Radius = { Thin = 0.48, Fed = 0.6 } -- studs, of the ball
local LEAP, RADIUS = ClingerMotion.Leap, ClingerMotion.Radius

local pi, sin, cos, exp = math.pi, math.sin, math.cos, math.exp
local SIDES = { Left = -1, Right = 1 }

type Leg = { name: string, side: number, index: number, parent: string, hip: Vector3, tip: Vector3, spot: Vector3, foot: Vector3?, from: Vector3, since: number, long: number, up: boolean, phase: number }
type Feeler = { name: string, side: number, base: Vector3, tip: Vector3, nextAt: number, began: number, kind: number, yaw: any, pitch: any, lay: any }
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, legs: { Leg }, feelers: { Feeler }, springs: { [string]: any }, eyes: any,
	t: number, seed: number, count: number, stride: number, last: CFrame?, speed: number, way: Vector3, turn: number, tidyAt: number, curl: number, alertFor: number, held: number, air: number, leapt: boolean, fed: number, wobble: number, wobbling: number, pace: number,
}

-- The fed body stands wider.
local function widen(state: State)
	for _, leg in state.legs do
		local wide = CFG.FedFeet[leg.index]
		leg.tip = Vector3.new(wide * leg.side, 0, leg.tip.Z)
		leg.spot = Vector3.new((wide + 0.01) * leg.side, 0, leg.spot.Z)
	end
end

-- `fed`: it has the fed body from the start.
function ClingerMotion.new(parts: { [string]: Part }, seed: number?, fed: boolean?): State
	local n = seed or 1
	local state: State = {
		parts = parts, pose = {}, legs = {}, feelers = {}, springs = {}, eyes = EYES.new(parts, n),
		t = 20 * MM.chance(n), seed = n, count = 0, stride = 0, last = nil, speed = 0, way = Vector3.new(), turn = 0, tidyAt = 0, curl = 0, alertFor = 0, held = 0, air = 0, leapt = false, fed = 0, wobble = 0, wobbling = 0, pace = 0,
	}
	for name, part in parts do
		state.pose[name] = CFrame.new()
		local index, side = string.match(name, "^Leg(%d)(%a+)$")
		if index and side then
			local i, s = tonumber(index) :: number, SIDES[side]
			table.insert(state.legs, {
				name = name, side = s, index = i, parent = part.parent :: string, hip = part.pivot,
				tip = Vector3.new(0.84 * s, 0, part.pivot.Z - 0.08 * (3 - i)),
				spot = Vector3.new(CFG.FootWide * s, 0, part.pivot.Z * CFG.FootLong),
				foot = nil, from = Vector3.new(), since = 1, long = 0.1, up = false, phase = (i * CFG.Wave + (if s > 0 then 0.5 else 0)) % 1,
			})
		end
		local feeler = string.match(name, "^Feeler(%a+)$")
		if feeler then
			local s = SIDES[feeler]
			table.insert(state.feelers, {
				name = name, side = s, base = part.pivot, tip = Vector3.new(0.46 * s, 0.06, -1.32), nextAt = state.t + 1 + 2 * MM.chance(n + s), began = -9, kind = 0,
				yaw = { x = 0, v = 0 }, pitch = { x = 0, v = 0 }, lay = { x = 0, v = 0 },
			})
		end
	end
	table.sort(state.legs, function(a, b) return a.name < b.name end) -- the same order everywhere
	if fed then state.fed = 1 widen(state) end
	return state
end

local function follow(state: State, key: string, goal: number, speed: number, dt: number): number
	local s = state.springs[key]
	if not s then s = { x = goal, v = 0 } state.springs[key] = s end
	return MM.follow(s, goal, speed, dt)
end

local FLAT: Ground = function(ahead) return CFrame.new(0, 0, -ahead) end

-- The turn of a body part that lies on the surface from one point ahead to another.
local function along(ground: Ground, back: number, front: number): CFrame
	local a, b = ground(back), ground(front)
	local look, up = (b.Position - a.Position).Unit, a.UpVector + b.UpVector
	local right = look:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.new(), right, right:Cross(look), -look)
end

-- The turn of a body part whose joint is at `from` and whose far end is at `to`, ahead (way 1) or behind (-1).
local function lieTo(from: Vector3, to: Vector3, way: number, beside: CFrame): CFrame
	local look = (to - from).Unit * way
	local up = beside.RightVector:Cross(look).Unit
	return CFrame.fromMatrix(Vector3.new(), look:Cross(up), up, -look)
end

-- A limb that turns about its joint so its tip is at `to`; what is missing it slides out from under the shell.
local function point(rest: Vector3, to: Vector3): CFrame
	local turn = MM.align(rest.Unit, to.Unit)
	local slide = to - turn * rest
	local far = slide.Magnitude
	if far > 0.16 then slide *= 0.16 / far end
	return turn + slide
end

-- Where its root is in a leap from one place onto another, `t` seconds after it began.
function ClingerMotion.leap(from: CFrame, to: CFrame, t: number): CFrame
	local u = math.clamp((t - LEAP.Spring) / (LEAP.Land - LEAP.Spring), 0, 1)
	if u <= 0 then return from end
	local spot = from.Position:Lerp(to.Position, u) + Vector3.new(0, 4 * LEAP.High * u * (1 - u), 0)
	return from.Rotation:Lerp(to.Rotation, MM.smooth(u ^ 0.72)) + spot
end

-- Shaken off: where its root is on the way from one place down to another, `u` from 0 to 1. It lands, and hops once more.
function ClingerMotion.fall(from: CFrame, to: CFrame, u: number): CFrame
	local far = (to.Position - from.Position).Magnitude
	local hop = 0.72 -- the share of the way at which it touches the ground first
	local first, second = math.clamp(u / hop, 0, 1), math.clamp((u - hop) / (1 - hop), 0, 1)
	local over = to.Position - from.Position
	local down = first * first -- it falls faster and faster
	local high = math.min(0.18 * far, 1.4) * 4 * first * (1 - first) + math.min(0.05 * far, 0.35) * 4 * second * (1 - second)
	local along = 1 - (1 - u) ^ 1.6
	return from.Rotation:Lerp(to.Rotation, MM.smooth(first)) + from.Position + Vector3.new(over.X * along, over.Y * down + high, over.Z * along)
end

-- Its place high on someone's back, and the surface there: the chest, and below it the hips and legs. All in world axes.
local UPRIGHT = CFrame.fromMatrix(Vector3.new(0, -0.1, 0.5), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
-- `low`: studs it sits lower, on someone who is awake and throws the head about.
function ClingerMotion.onBack(chest: CFrame, hips: CFrame, low: number?): (CFrame, Ground)
	local down = low or 0
	local root = chest * UPRIGHT * CFrame.new(0, 0, down)
	local waist = down - 0.7 -- studs ahead of its middle where the chest ends
	local bottom = chest * Vector3.new(0, -0.8, 0.5)
	local below = root:Inverse() * (CFrame.fromMatrix(bottom, hips.RightVector, -hips.LookVector))
	return root, function(ahead: number): CFrame
		if ahead >= waist then return CFrame.new(0, 0, -ahead) end
		return below * CFrame.new(0, 0, waist - ahead)
	end
end

-- It passes from one thing it stands on (`was`) to another (`now`): its feet stay where they are.
function ClingerMotion.carry(state: State, was: CFrame, now: CFrame)
	local over = now:Inverse() * was
	for _, leg in state.legs do
		if leg.foot then leg.foot, leg.from = over * leg.foot, over * leg.from end
	end
	if state.last then state.last = over * state.last end
end

-- Its legs -----------------------------------------------------------------------------------------------------------------------------------------
local function walkLegs(state: State, dt: number, input: Input, on: CFrame, ground: Ground, held: { [string]: CFrame }, spread: number)
	local base = on:Inverse() * input.root
	local rate = state.speed / CFG.Cycle -- cycles a second
	local moving = state.speed > 0.25
	local toRoot = base:Inverse()
	local all = spread
	for _, leg in state.legs do
		local spread = if input.mode == "leaping" then all else MM.smooth(math.clamp(2.2 * all - 0.3 * (leg.index - 1), 0, 1))
		local lead = if moving then state.way * math.min(CFG.Lead, state.speed * 0.5) else Vector3.new()
		local at = leg.spot + lead
		local spot = ground(-at.Z) * Vector3.new(at.X, 0, 0)
		if not leg.foot then leg.foot = base * spot end
		local phase = (state.stride + leg.phase) % 1
		if leg.up then
			leg.since += dt
			local u = leg.since / leg.long
			local s = MM.smooth(u)
			local a = (toRoot * leg.from):Lerp(spot, s)
			local lift = ground(-a.Z).UpVector * (CFG.StepHigh * sin(pi * math.clamp(u, 0, 1)))
			leg.foot = base * (a + lift)
			if u >= 1 then leg.up = false leg.foot = base * spot end
		else
			local off = (toRoot * (leg.foot :: Vector3) - spot).Magnitude
			local due = moving and phase < CFG.Swing and off > 0.05 or off > 0.3
			if not due and not moving and off > CFG.Loose and state.t > state.tidyAt then due = true state.tidyAt = state.t + CFG.Tidy end
			if due then
				leg.up, leg.since, leg.from = true, 0, leg.foot :: Vector3
				leg.long = math.max(CFG.Least, if moving then CFG.Swing * 0.9 / math.max(rate, 0.01) else 0.16)
				leg.long = math.min(leg.long, 0.2)
			end
		end
		local foot = toRoot * (leg.foot :: Vector3)
		if spread > 0 then -- in the air: wide open, ready to close
			local t = (input.since or 0)
			local push = MM.swell(t, LEAP.Spring - 0.05, LEAP.Spring + 0.05, LEAP.Spring + 0.06, LEAP.Spring + 0.2)
			local open = Vector3.new(0.86 * leg.side, -0.16 * MM.between(t, LEAP.Spring + 0.06, LEAP.Spring + 0.2) * (1 - MM.between(t, LEAP.Land - 0.14, LEAP.Land)) + 0.03 * leg.side * sin(t * 31 + leg.index), leg.spot.Z * 1.12 + 0.24 * push - 0.07 * (1 - push) - (if leg.index > 3 then 0.16 * MM.between(t, LEAP.Land - 0.2, LEAP.Land - 0.04) else 0))
			foot = foot:Lerp(open, spread)
			if spread > 0.99 then leg.foot, leg.up = base * foot, false end
		end
		local up = held[leg.parent]
		local rest = leg.tip - leg.hip
		local to = up:PointToObjectSpace(foot) + state.parts[leg.parent].pivot - leg.hip
		local tuck = MM.between(state.curl, 0, 0.75)
		if tuck > 0 then to = to:Lerp(Vector3.new(-0.12 * leg.side, -0.3, 0.1 * (leg.index - 3)), tuck) end
		state.pose[leg.name] = point(rest, to)
	end
end

-- Its feelers --------------------------------------------------------------------------------------------------------------------------------------
local function feel(state: State, dt: number, input: Input, front: CFrame, ground: Ground)
	local wall = front:VectorToObjectSpace(ground(2).Position - ground(1.1).Position)
	local ahead = if input.head and input.mode == "feeding" then 0 else math.clamp(math.atan2(wall.Y, -wall.Z), 0, 1.3)
	local t, mode = state.t, input.mode
	for k, f in state.feelers do
		local yaw, pitch, lay, speed = 0, 0, 0, 11
		if t > f.nextAt then
			state.count += 1
			local n = state.seed * 17 + state.count
			f.began, f.kind = t, MM.chance(n)
			f.nextAt = t + CFG.Feel[1] + (CFG.Feel[2] - CFG.Feel[1]) * MM.chance(n + 0.5)
		end
		local a = t - f.began
		if mode == "alert" then -- both go up, one after the other, and point at whoever it is; then nothing moves
			local risen = MM.between(state.alertFor, 0.12 + 0.3 * (k - 1), 0.42 + 0.3 * (k - 1))
			pitch = 0.62 * risen
			if input.look then
				local to = front:PointToObjectSpace(input.look)
				yaw = math.clamp(math.atan2(-to.X, -to.Z), -0.8, 0.8) * risen + 0.3 * f.side * risen
			end
			speed = 16
		elseif mode == "leaping" then -- laid back along its sides, then reaching
			local s = input.since or 0
			local back = 1 - MM.between(s, LEAP.Land - 0.06, LEAP.Land + 0.1)
			yaw, pitch, speed = -0.75 * f.side * back + 0.2 * f.side * (1 - back), 0.1 * back + 0.5 * (1 - back), 22
		elseif mode == "feeding" and input.head then
			lay = 1
		elseif state.speed > 0.4 then -- on its way they tap the ground in turn
			local tap = sin(state.stride * 2 * pi * 0.5 + (if f.side > 0 then pi else 0))
			yaw, pitch, speed = 0.12 * f.side + 0.2 * tap, 0.1 + 0.12 * tap, 24
		else -- at rest: one sweeps or taps, the other lies still
			local go = MM.swell(a, 0, 0.16, 0.34, 0.6)
			if f.kind < 0.5 then yaw = 0.5 * go * (if f.kind < 0.25 then 1 else -1) pitch = 0.22 * go
			else pitch = 0.3 * MM.swell(a, 0, 0.12, 0.13, 0.24) + 0.24 * MM.swell(a, 0.26, 0.36, 0.37, 0.5) end
			if mode == "holding" then yaw, pitch = 0.35 * go * f.side, 0.25 + 0.2 * go end
			if state.leapt and state.held < 0.6 then -- they whip on over its head as it stops
				local w = CFG.Whip
				local a = state.held - 0.03 * k
				pitch, speed = pitch - w[1] * exp(-w[2] * math.max(0, a)) * sin(w[3] * math.max(0, a)), 34
			end
		end
		if state.curl > 0 then -- folded in under the shell, and the last thing to come out again
			local fold = MM.between(state.curl, 0.05, 0.6)
			yaw, pitch = yaw * (1 - fold) - 2.5 * f.side * fold, pitch * (1 - fold) - 0.08 * fold
		end
		pitch += ahead -- up along a wall in front of it
		yaw, pitch, lay = MM.follow(f.yaw, yaw, speed, dt), MM.follow(f.pitch, pitch, speed, dt), MM.follow(f.lay, lay, 5 - k, dt)
		local rest = f.tip - f.base
		local to = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * rest
		if lay > 0.001 and input.head then
			-- flat on the back of the head; now and then they press, one after the other
			local press = MM.pulse((t + 0.25 * k) % CFG.Press, 0.3, 0.7)
			local spot = input.head * Vector3.new((0.4 - 0.05 * press) * f.side, -0.14 + 0.07 * press, 0.645)
			local far = front:PointToObjectSpace(spot) + state.parts.Front.pivot - f.base
			to = to:Lerp(far, lay) + Vector3.new(0, 0.3 * 4 * lay * (1 - lay), 0)
		end
		state.pose[f.name] = point(rest, to)
	end
end

function ClingerMotion.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, number, number)
	state.t += dt
	local t, mode, parts, pose = state.t, input.mode, state.parts, state.pose
	local on, ground = input.on or CFrame.new(), input.ground or FLAT
	local flying = mode == "leaping" and (input.since or 0) > LEAP.Spring and (input.since or 0) < LEAP.Land
	-- how it goes over what it stands on
	local here = on:Inverse() * input.root
	local last = state.last or here
	state.last = here
	local gone = last:PointToObjectSpace(here.Position) / dt
	local swing = last.Rotation:Inverse() * here.Rotation
	local turned = math.atan2(-swing.LookVector.X, -swing.LookVector.Z) / dt
	local free = flying or state.curl > 0.3 or gone.Magnitude > 40
	local speed = if free then 0 else gone.Magnitude + 0.6 * math.abs(turned)
	state.speed = follow(state, "speed", speed, 40, dt)
	state.turn = follow(state, "turn", if free then 0 else turned, 14, dt)
	if not free and gone.Magnitude > 0.05 then state.way = gone.Unit end
	state.stride += (if free then 0 else speed) * dt / CFG.Cycle
	state.alertFor = if mode == "alert" then state.alertFor + dt else 0
	if mode == "leaping" then state.leapt = true elseif mode ~= "holding" then state.leapt = false end
	state.held = if mode == "holding" or mode == "feeding" then state.held + dt else 0
	state.curl = math.clamp(state.curl + dt / (if input.curl then CFG.Curl else -CFG.Uncurl), 0, 1)
	local curl = MM.smooth(state.curl)

	-- the three parts of its body lie along the ground
	local run = math.clamp(state.speed / 4, 0, 1)
	local breath = 0.5 - 0.5 * cos(2 * pi * t / CFG.Breath)
	if input.breath then breath = follow(state, "breath", input.breath, 2 / CFG.Later, dt) end
	local arch = CFG.BreathHigh * breath * (1 - run)
	local low = if state.held > 0 then CFG.Grip else CFG.Low
	local lift = follow(state, "lift", low + (CFG.Walk - low) * run, 12, dt)
	local down = 0 -- how far it has shrunk for the leap
	local nose, rump, high, long, back, quick, tilt = 0, 0, 0, 0, 0, 26, 0 -- tilt: radians its middle stands off, hinged at the front
	if mode == "alert" then
		local seen = MM.between(state.alertFor, 0, 0.3)
		nose, high = 0.13 * seen, 0.05 * seen
	elseif mode == "leaping" then
		local s = input.since or 0
		-- lower and tighter, back on its hind legs, its tail trembling: the warning
		down = FLOW.drawn(s, 0, LEAP.Spring, LEAP.Spring + 0.07)
		-- the front goes up first and the tail pushes after it; then the whole body is one bow, belly first; the front comes to the back first
		local off = MM.swell(s, LEAP.Spring - 0.02, LEAP.Spring + 0.05, LEAP.Spring + 0.08, LEAP.Spring + 0.2)
		local bow = MM.swell(s, LEAP.Spring + 0.04, LEAP.Spring + 0.17, LEAP.Land - 0.16, LEAP.Land)
		tilt = MM.between(s, LEAP.Land - 0.2, LEAP.Land)
		nose = -CFG.Spring[1] * down + 0.45 * off + CFG.Bow[1] * bow
		rump = -CFG.Spring[2] * down - 0.3 * off + CFG.Bow[2] * bow + CFG.Slap[2] * tilt + CFG.Tremble * down * down * down * sin(46 * s)
		tilt *= CFG.Slap[1]
		high = CFG.Spring[3] * down
		back = CFG.Back * down
		long = -CFG.Short * down + CFG.Long * math.max(off, bow)
		quick = 40
	elseif state.held > 0 then
		-- the front holds; the middle slaps down, then the tail; it gives, and draws itself tight
		local slap = CFG.Slap
		local from = if state.leapt then 1 else 0
		tilt = from * slap[1] * (1 - MM.between(state.held, 0, slap[3]))
		rump = from * slap[2] * (1 - MM.between(state.held, 0.6 * slap[3], slap[3] + slap[4]))
		high = 0.3 * (1 - from) * (1 - MM.between(state.held, 0, 0.11)) - 0.03 * MM.swell(state.held, 0.08 + 0.05 * from, 0.14 + 0.04 * from, 0.16 + 0.07 * from, 0.34 + 0.08 * from)
		quick = 40
	end
	if state.fed > 0 then -- every start and stop sends a swing through its soft rolls
		local w = CFG.Wobble
		local kick = state.speed - (state.pace)
		state.pace = state.speed
		state.wobbling += (-w[1] * w[1] * state.wobble - 2 * w[2] * state.wobbling) * dt + kick * w[3] * w[1]
		state.wobble = math.clamp(state.wobble + state.wobbling * dt, -0.07, 0.07)
		high += 0.6 * state.wobble
		rump += 1.4 * state.wobble
		nose -= 0.7 * state.wobble
	end
	nose = follow(state, "nose", nose, quick, dt)
	rump = follow(state, "rump", rump, quick, dt)
	high = follow(state, "high", high, quick, dt)
	long = follow(state, "long", long, quick, dt)
	tilt = follow(state, "tilt", tilt, quick, dt)
	local bend = math.clamp(state.turn * CFG.Bend, -CFG.BendMax, CFG.BendMax)
	local late = follow(state, "late", bend, 9, dt)
	local rock = CFG.Roll * (1 + 0.8 * state.fed) * run * sin(state.stride * 2 * pi)
	local shake = 0.03 * run * sin(state.stride * 2 * pi + 0.9)

	local middle = along(ground, -0.42, 0.42) * CFrame.Angles(-tilt, shake, rock)
	local pm = parts.Middle.pivot
	local seat = (ground(0.42).Position + ground(-0.42).Position) / 2
	local spot = seat + middle * Vector3.new(0, pm.Y + lift + high + arch, pm.Z + back) + Vector3.new(0, 0.42 * sin(tilt), 0)
	-- rolled up, the middle rides on top of the ball
	spot = spot:Lerp(Vector3.new(0, 0.66, 0.06), curl)
	-- and rises in time, so nose and tail do not go through the ground as they turn under
	local under = CFG.CurlTurn * curl
	if curl > 0 then spot = Vector3.new(spot.X, math.max(spot.Y, 0.05 + 0.62 * sin(under) + 0.29 * sin(2 * under)), spot.Z) end
	local mid = middle.Rotation + spot
	pose.Root = CFrame.new()
	pose.Middle = mid.Rotation + (spot - pm)
	-- nose and tail reach for the ground at their own ends, so they stay down as the back rises, and go up along a wall
	local tip = Vector3.new(0, pm.Y + lift + high, 0)
	local fore = lieTo(mid * (parts.Front.pivot - pm), ground(0.98) * tip, 1, middle)
	local aft = lieTo(mid * (parts.Tail.pivot - pm), ground(-1.05) * tip, -1, middle)
	local front = middle:Inverse() * fore * CFrame.Angles(0, bend, 0) * CFrame.Angles(nose, 0, 0)
	local tail = middle:Inverse() * aft * CFrame.Angles(0, -late, 0) * CFrame.Angles(-rump, 0, 0)
	-- drawn in, its ends slide under the plates of the middle; stretched, they slide out
	pose.Front = CFrame.new(0, 0, -long) * front:Lerp(CFrame.Angles(-CFG.CurlTurn, 0, 0), curl)
	pose.Tail = CFrame.new(0, 0, 1.15 * long) * tail:Lerp(CFrame.Angles(CFG.CurlTurn, 0, 0), curl)
	local frontNow = mid * CFrame.new(parts.Front.pivot - pm) * pose.Front
	local tailNow = mid * CFrame.new(parts.Tail.pivot - pm) * pose.Tail

	local spread = 0
	if mode == "leaping" then
		local s = input.since or 0
		spread = MM.between(s, LEAP.Spring - 0.05, LEAP.Spring + 0.05)
		state.air = spread
	else
		-- after the landing the legs close, from the front to the back
		state.air = math.max(0, state.air - dt / CFG.Close)
		spread = state.air
	end
	walkLegs(state, dt, input, on, ground, { Middle = mid, Front = frontNow, Tail = tailNow }, spread)
	feel(state, dt, input, frontNow, ground)
	local sees = mode == "alert" or (mode == "leaping" and (input.since or 0) < LEAP.Land)
	EYES.update(state.eyes, dt, pose, if sees and input.look then parts.Front.pivot + frontNow:PointToObjectSpace(input.look) else nil, down)

	-- the ball takes over while everything is on the move
	pose.Rolled = CFrame.Angles(input.spin or 0, 0, 0)
	if state.curl < CFG.Ball then return pose, 0, state.fed end
	if state.fed == 0 and input.fed then widen(state) end
	if state.fed > 0 or input.fed then state.fed = math.min(1, state.fed + dt / CFG.Swell) end
	local tight = MM.smooth((state.curl - CFG.Ball) / (1 - CFG.Ball))
	local size = CFG.BallFrom + (1 - CFG.BallFrom) * tight
	if state.fed > 0 then local thin = RADIUS.Thin / RADIUS.Fed size *= thin + (1 - thin) * MM.smooth(state.fed) end
	-- as it comes loose on the ground the ball gives upwards, not into the floor
	if not input.curl then pose.Rolled += Vector3.new(0, math.max(0, size - 1) * (if state.fed > 0 then RADIUS.Fed else RADIUS.Thin), 0) end
	return pose, size, state.fed
end

return ClingerMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.ClingerRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the Clinger: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from clinger-v2/Clinger.json; do not edit.
-- Public: ClingerRig.Parts (what ClingerMotion.new takes).
return {
	Parts = {
		Eye1 = { parent = "Front", pivot = Vector3.new(0.0357, 0.3581, -0.8701), centre = Vector3.new(0.0189, 0.2894, -0.8064), eye = 1, most = 8, looks = Vector3.new(0.1667, 0.7343, -0.658) },
		Eye2 = { parent = "Front", pivot = Vector3.new(-0.1535, 0.3291, -0.8723), centre = Vector3.new(-0.1338, 0.2798, -0.8194), eye = 2, most = 8, looks = Vector3.new(-0.2426, 0.6523, -0.7181) },
		Eye3 = { parent = "Front", pivot = Vector3.new(0.2044, 0.323, -0.8503), centre = Vector3.new(0.1847, 0.279, -0.8166), eye = 3, most = 8, looks = Vector3.new(0.3272, 0.751, -0.5736) },
		Eye4 = { parent = "Front", pivot = Vector3.new(-0.0927, 0.3924, -0.771), centre = Vector3.new(-0.0843, 0.3602, -0.7524), eye = 4, most = 8, looks = Vector3.new(-0.2302, 0.8495, -0.4747) },
		FeelerLeft = { parent = "Front", pivot = Vector3.new(-0.13, 0.17, -0.8), centre = Vector3.new(-0.2795, 0.12, -1.111) },
		FeelerRight = { parent = "Front", pivot = Vector3.new(0.13, 0.17, -0.8), centre = Vector3.new(0.2795, 0.12, -1.111) },
		Front = { parent = "Middle", pivot = Vector3.new(-0, 0.2, -0.35), centre = Vector3.new(-0.0101, 0.2888, -0.7906) },
		Leg1Left = { parent = "Tail", pivot = Vector3.new(-0.32, 0.13, 0.55), centre = Vector3.new(-0.6129, 0.1047, 0.4652) },
		Leg1Right = { parent = "Tail", pivot = Vector3.new(0.32, 0.13, 0.55), centre = Vector3.new(0.6129, 0.1047, 0.4652) },
		Leg2Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, 0.28), centre = Vector3.new(-0.6129, 0.1045, 0.2376) },
		Leg2Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, 0.28), centre = Vector3.new(0.6129, 0.1045, 0.2376) },
		Leg3Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, 0), centre = Vector3.new(-0.6129, 0.1044, -0) },
		Leg3Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, 0), centre = Vector3.new(0.6129, 0.1044, -0) },
		Leg4Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, -0.28), centre = Vector3.new(-0.6129, 0.1045, -0.2376) },
		Leg4Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, -0.28), centre = Vector3.new(0.6129, 0.1045, -0.2376) },
		Leg5Left = { parent = "Front", pivot = Vector3.new(-0.32, 0.13, -0.52), centre = Vector3.new(-0.6129, 0.1047, -0.4352) },
		Leg5Right = { parent = "Front", pivot = Vector3.new(0.32, 0.13, -0.52), centre = Vector3.new(0.6129, 0.1047, -0.4352) },
		Light1 = { parent = "Eye1", pivot = Vector3.new(0.012, 0.2635, -0.7789), centre = Vector3.new(0.0094, 0.2553, -0.7712), light = 1, rise = Vector3.new(0.0021, 0.0091, -0.0081) },
		Light2 = { parent = "Eye2", pivot = Vector3.new(-0.1257, 0.2589, -0.7968), centre = Vector3.new(-0.1235, 0.253, -0.7903), light = 2, rise = Vector3.new(-0.0023, 0.0063, -0.0069) },
		Light3 = { parent = "Eye3", pivot = Vector3.new(0.1777, 0.2599, -0.804), centre = Vector3.new(0.1749, 0.2549, -0.8003), light = 3, rise = Vector3.new(0.0024, 0.0055, -0.0042) },
		Light4 = { parent = "Eye4", pivot = Vector3.new(-0.0808, 0.3456, -0.7426), centre = Vector3.new(-0.0799, 0.3426, -0.741), light = 4, rise = Vector3.new(-0.0009, 0.0032, -0.0018) },
		Middle = { parent = "Root", pivot = Vector3.new(-0, 0.2, 0.1), centre = Vector3.new(0, 0.2552, 0.0294) },
		Rolled = { parent = "Root", pivot = Vector3.new(-0, 0.5, 0), centre = Vector3.new(-0, 0.5, 0) },
		Root = { pivot = Vector3.new(-0, 0, 0), centre = Vector3.new(-0, 0, 0) },
		Tail = { parent = "Middle", pivot = Vector3.new(-0, 0.2, 0.45), centre = Vector3.new(0, 0.1995, 0.7824) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number? } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreatureData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every creature that has a body of its own: its numbers, its attacks, how it is built. (Animals to hunt are in Skills.SkillConfig.)
-- Dependencies: none.
-- Public: CreatureData.Kinds[kind], Order, Service, View, Ring, ringAt(seconds) -> studs.

export type Attack = {
	kind: string, -- "light" | "heavy": how much of it a guard and a parry take, as with every weapon
	damage: number, poise: number, knockback: number?, stun: number?,
	reach: { number }, -- studs from its middle at which it chooses this one: from, to
	aside: number?, -- radians it turns off its target: both its arms pass beside someone straight ahead
	armor: boolean?, -- light blows do not stop it
	rest: { number }, -- seconds before its next attack: least, most
}
export type Body = { from: Vector3, to: Vector3, radius: number }
export type Kind = {
	name: string, desc: string, -- what players may read about it
	mind: string, -- CreatureMinds
	body: string, -- the template in ReplicatedStorage.Creatures
	health: number, speed: number, stroll: number, -- studs a second when it hunts and when it does not
	notice: number, giveUp: number, -- studs
	root: Vector3, float: number, -- its HumanoidRootPart, and how far the underside of that hangs over the ground
	glow: number?, -- how strongly the lights in its eyes shine (none: CreatureMeshes)
	height: number?, -- studs from the ground to the point its model was made about (none: 0)
	turn: number?, -- radians a second it can turn at most; none: at once
	hit: { radius: number, below: number, above: number, back: number }?, -- its body for blades, studs from the middle of the root
	bodies: { Body }?, -- the same for a large one: studs from the spot on the ground under it, forward -Z; only what a blade can reach counts
	attacks: { [string]: Attack },
	own: { [string]: any }, -- what only its mind reads. A Hunter: Alert, Rouse (seconds it watches, and stands up before its first attack), Engage (studs), Dash, Pause, Roam (studs, seconds, studs from home)
}

local CreatureData = {}

CreatureData.Service = {
	ThinkHz = 10, FarHz = 1, Far = 160, -- decisions a second near a player, and further off than Far studs
	Most = 40, -- alive at once on the whole server
	Remains = 6, -- seconds a dead one lies there
}

CreatureData.View = {
	Far = 140, Near = 50, FarHz = 20, -- studs: beyond Far nothing moves, closer than Near every frame
	NearHz = { [0] = 30, [1] = 45, [2] = 240, [3] = 240 }, -- per quality level
	Behind = 20, -- studs: one out of view still moves when it is this close
}

CreatureData.Kinds = {
	Clinger = {
		name = "Clinger", desc = "Small and quick. Leaps onto your back and drinks; a dodge shakes it off.",
		mind = "Clinger", body = "Clinger",
		health = 45, speed = 15, stroll = 7, notice = 32, giveUp = 70,
		root = Vector3.new(1.3, 0.5, 1.8), float = 0.1,
		hit = { radius = 1.2, below = 0.3, above = 2.5, back = 0 }, -- far taller than it is: blades swing at the height of a person's chest
		attacks = {
			Leap = { kind = "light", damage = 5, poise = 12, reach = { 4, 12 }, rest = { 1.6, 2.8 } },
		},
		own = {
			Alert = 0.9, -- seconds it watches you before it comes
			Dash = { 3, 8 }, Pause = { 0.8, 3.5 }, Roam = 24, -- it goes in short dashes: studs, seconds between two, studs from home
			Low = 0.35, -- studs it sits lower on the back of someone awake than on a sleeper's
			Hold = 1.2, -- seconds from taking hold to the first mouthful
			Sip = 1.4, Sips = 6, Drink = 3, Heal = 6, -- seconds between mouthfuls, how many, health each takes from you and gives it
			Slow = 0.7, -- how fast someone it sits on still is
			Throw = { 7, 0.75 }, Dazed = 1.5, -- studs and seconds it flies when shaken off, rolled up; seconds it then lies there
			Flee = 16, -- studs it rolls away once it has fed
		},
	},
	Keeper = { -- without a sleeper: it crawls, and rolls up to strike
		name = "Keeper", desc = "Crawls low like an insect and rears up to strike with two long arms.",
		mind = "Hunter", body = "FieldKeeperCrawl",
		health = 220, speed = 11, stroll = 4, notice = 38, giveUp = 90,
		root = Vector3.new(3, 2, 5), float = 0.6, height = 3, turn = 2.6,
		bodies = {
			{ from = Vector3.new(0, 0.6, -0.4), to = Vector3.new(0, 5, 0), radius = 1.5 },
			{ from = Vector3.new(0, 5, -0.6), to = Vector3.new(0, 6, -3), radius = 1.3 },
			{ from = Vector3.new(0, 1.4, 0), to = Vector3.new(0, 1.2, 4), radius = 1.6 },
		},
		attacks = {
			Lash = { kind = "light", damage = 12, poise = 18, reach = { 5, 10 }, rest = { 0.2, 0.9 } },
			Sweep = { kind = "light", damage = 10, poise = 22, reach = { 3, 9 }, rest = { 0.2, 0.9 } },
			Embrace = { kind = "heavy", damage = 20, poise = 45, knockback = 30, reach = { 4, 10 }, rest = { 1.2, 2 }, aside = math.rad(18), armor = true },
		},
		own = { Alert = 1.1, Engage = 9, Rouse = 1.5, Dash = { 6, 14 }, Pause = { 1.5, 4 }, Roam = 30 },
	},
	Stooper = { -- without its sleepers
		name = "Stooper", desc = "Slow and high on its legs. A sickle on one arm, a lash on the other.",
		mind = "Hunter", body = "Stooper",
		health = 480, speed = 4.8, stroll = 2.6, notice = 45, giveUp = 80,
		root = Vector3.new(5, 5, 8), float = 2, height = 3, turn = 0.9,
		bodies = {
			{ from = Vector3.new(-6, 0.5, 4), to = Vector3.new(-4.5, 5, 6), radius = 1.1 }, { from = Vector3.new(6, 0.5, 4), to = Vector3.new(4.5, 5, 6), radius = 1.1 },
			{ from = Vector3.new(-7.5, 0.5, 10), to = Vector3.new(-6, 5, 10.5), radius = 1.1 }, { from = Vector3.new(7.8, 0.5, 10), to = Vector3.new(6, 5, 10.5), radius = 1.1 },
			{ from = Vector3.new(-6.5, 0.5, 18), to = Vector3.new(-5, 5, 17), radius = 1.1 }, { from = Vector3.new(7, 0.5, 18), to = Vector3.new(5.5, 5, 17), radius = 1.1 },
			{ from = Vector3.new(0.5, 5.5, 0.5), to = Vector3.new(0.5, 10, 2), radius = 2.2 }, -- its hanging head
			{ from = Vector3.new(0.6, 7, 15), to = Vector3.new(0.5, 1.5, 19), radius = 1.8 }, -- its tail
		},
		attacks = {
			Sweep = { kind = "light", damage = 18, poise = 30, reach = { 4, 11 }, rest = { 0, 0.4 } },
			Reap = { kind = "heavy", damage = 26, poise = 45, knockback = 24, reach = { 2, 5.6 }, rest = { 0, 0.4 } },
		},
		own = { Alert = 1.6, Engage = 10, Rouse = 0.6, Dash = { 5, 12 }, Pause = { 3, 7 }, Roam = 24 },
	},
	ElderMind = { -- its walking form
		name = "Elder Mind", desc = "The greatest of them, on its legs. Four lances, and a stamp that runs through the ground: jump it.",
		mind = "Hunter", body = "ElderWalker",
		health = 2200, speed = 13, stroll = 6, notice = 90, giveUp = 170,
		root = Vector3.new(9, 8, 16), float = 5, height = 14, turn = 0.75,
		bodies = {
			{ from = Vector3.new(-10, 0.5, -25), to = Vector3.new(-12.5, 11, -20.5), radius = 1.7 }, { from = Vector3.new(10, 0.5, -25), to = Vector3.new(12.5, 11, -20.5), radius = 1.7 },
			{ from = Vector3.new(-16.4, 0.5, 0.7), to = Vector3.new(-13, 13, 3.5), radius = 1.6 }, { from = Vector3.new(16.4, 0.5, 0.7), to = Vector3.new(13, 13, 3.5), radius = 1.6 },
			{ from = Vector3.new(-16.9, 0.5, 14.7), to = Vector3.new(-13, 12, 14.5), radius = 1.6 }, { from = Vector3.new(16.9, 0.5, 14.7), to = Vector3.new(13, 12, 14.5), radius = 1.6 },
			{ from = Vector3.new(-15.4, 0.5, 29.7), to = Vector3.new(-12.8, 10, 25.5), radius = 1.6 }, { from = Vector3.new(15.4, 0.5, 29.7), to = Vector3.new(12.8, 10, 25.5), radius = 1.6 },
			{ from = Vector3.new(0, 12, 6), to = Vector3.new(-2, 9, 18), radius = 4 }, -- its belly
			{ from = Vector3.new(-2, 8, 18), to = Vector3.new(-3, 3, 34), radius = 3 }, -- its tail
		},
		attacks = {
			Lance = { kind = "light", damage = 24, poise = 35, reach = { 20, 36 }, rest = { 0.5, 1.2 } },
			Volley = { kind = "light", damage = 14, poise = 25, reach = { 19, 34 }, rest = { 1, 2 }, armor = true },
			Stamp = { kind = "heavy", damage = 30, poise = 60, knockback = 40, reach = { 0, 30 }, rest = { 1.2, 2.4 }, armor = true },
		},
		own = { Alert = 1.8, Engage = 28, Rouse = 0.8, Dash = { 20, 40 }, Pause = { 2, 6 }, Roam = 70 },
	},
} :: { [string]: Kind }
CreatureData.Order = { "Clinger", "Keeper", "Stooper", "ElderMind" }

-- The ring a stamp sends out over the ground, from the spot `Ahead` studs before its middle: it starts `From` studs wide and runs `Far` studs further in
-- `Seconds`, slower and slower (its speed halves `Halves` times a second). It wounds whoever stands on the ground where it passes.
CreatureData.Ring = { Ahead = 26, From = 6, Far = 30, Seconds = 1.3, Halves = 1.5, Thick = 1.4, High = 1 } -- High: studs off the ground at which someone is over it

function CreatureData.ringAt(seconds: number): number
	local R = CreatureData.Ring
	return R.From + R.Far * (1 - 2 ^ (-R.Halves * math.clamp(seconds, 0, R.Seconds))) / (1 - 2 ^ (-R.Halves * R.Seconds))
end

return CreatureData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreatureMeshes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the skinned meshes of one creature on this client: which of its shapes and details show, their bones, tint and fade. They may stream in later, or go.
-- Dependencies: QualityService. Meshes as roblox/install/install_creatures.lua files them (attributes Detail, Shape, Rest; the model's MidFrom, FarFrom).
-- Public: new(model, known, glow?) -> view; choose(view, dist); pose(view, pose); place(view, root, origin); shape(view, { [shape]: true }?); tint(view, dark); fade(view, fade); drop(view).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	-- the lighter meshes come this much nearer on the lower quality levels; and a body changes back only when it is this much closer again
	Detail = { [0] = 0.5, [1] = 0.75, [2] = 1, [3] = 1 }, Keep = 0.9,
	Glow = 3, -- EmissiveStrength of the points of light in its eyes; not looked at in Studio yet
}
local DETAILS = { "Near", "Mid", "Far" }

type Look = { inst: BasePart | SurfaceAppearance, color: Color3, glow: number? } -- glow: its lights, drawn in its emissive mask
export type Set = { bones: { [string]: { Bone } }, pieces: { BasePart } }
export type Shape = { sets: { [string]: Set }, detail: string }
export type View = {
	model: Model, known: { [string]: any }, shapes: { [string]: Shape }, on: { [string]: boolean }?,
	glow: number, tints: { Look }, dark: number, faded: number, links: { RBXScriptConnection },
}

local CreatureMeshes = {}

local function shapeOf(view: View, mesh: Instance?): (Shape, string)
	local name = (mesh and mesh:GetAttribute("Shape") or "") :: string
	local shape = view.shapes[name]
	if not shape then
		shape = { sets = {}, detail = "Near" }
		for _, detail in DETAILS do shape.sets[detail] = { bones = {}, pieces = {} } end
		view.shapes[name] = shape
	end
	return shape, name
end

local function setOf(view: View, mesh: Instance?): Set
	local shape = shapeOf(view, mesh)
	local detail = mesh and mesh:GetAttribute("Detail")
	return shape.sets[if type(detail) == "string" and shape.sets[detail] then detail else "Near"]
end

local function shows(view: View, name: string): boolean
	local on = view.on
	return on == nil or name == "" or on[name] == true
end

-- What shows now has the transparency of the moment, everything else is hidden.
local function reveal(view: View, name: string)
	local shape = view.shapes[name]
	for detail, set in shape.sets do
		local seen = if detail == shape.detail and shows(view, name) then view.faded else 1
		for _, part in set.pieces do part.Transparency = seen end
	end
end

local function take(view: View, inst: Instance)
	if inst:IsA("Bone") then
		if view.known[inst.Name] then
			local bones = setOf(view, inst:FindFirstAncestorWhichIsA("BasePart")).bones
			bones[inst.Name] = bones[inst.Name] or {}
			table.insert(bones[inst.Name], inst)
		end
	elseif inst:IsA("BasePart") then
		local shape, name = shapeOf(view, inst)
		local set = setOf(view, inst)
		table.insert(set.pieces, inst)
		table.insert(view.tints, { inst = inst, color = inst.Color })
		inst.Transparency = if set == shape.sets[shape.detail] and shows(view, name) then view.faded else 1
	elseif inst:IsA("SurfaceAppearance") then
		local glow = if inst.EmissiveMaskContent ~= Content.none then view.glow else nil
		if glow then inst.EmissiveStrength = glow * (1 - view.dark) end
		table.insert(view.tints, { inst = inst, color = inst.Color, glow = glow })
	end
end

local function lose(view: View, inst: Instance)
	if not (inst:IsA("Bone") or inst:IsA("BasePart") or inst:IsA("SurfaceAppearance")) then return end
	for _, shape in view.shapes do
		for _, set in shape.sets do
			for _, list in { set.pieces :: { any }, set.bones[inst.Name] or {} :: { any } } do
				local at = table.find(list, inst)
				if at then table.remove(list, at) end
			end
		end
	end
	for i = #view.tints, 1, -1 do
		if view.tints[i].inst == inst then table.remove(view.tints, i) end
	end
end

-- known: the names of the bones that will be moved. glow: how strongly its lights shine.
function CreatureMeshes.new(model: Model, known: { [string]: any }, glow: number?): View
	local view: View = { model = model, known = known, shapes = {}, on = nil, glow = glow or CFG.Glow, tints = {}, dark = 0, faded = 0, links = {} }
	for _, inst in model:GetDescendants() do take(view, inst) end
	table.insert(view.links, model.DescendantAdded:Connect(function(inst) take(view, inst) end))
	table.insert(view.links, model.DescendantRemoving:Connect(function(inst) lose(view, inst) end))
	return view
end

-- The meshes for this distance; a set that has not arrived is passed over for the next finer, or any that has.
function CreatureMeshes.choose(view: View, dist: number)
	local scale = CFG.Detail[QualityService.GetLevel()] or 1
	local model = view.model
	local from = { 0, (model:GetAttribute("MidFrom") or math.huge) :: number, (model:GetAttribute("FarFrom") or math.huge) :: number }
	for name, shape in view.shapes do
		local wanted = 1
		for i = 2, 3 do
			local keep = if i <= (table.find(DETAILS, shape.detail) or 1) then CFG.Keep else 1
			if dist > from[i] * scale * keep then wanted = i end
		end
		-- a set is whole once it has as many meshes as the fullest one: never a body without its head
		local all = 0
		for _, set in shape.sets do all = math.max(all, #set.pieces) end
		while wanted > 1 and #shape.sets[DETAILS[wanted]].pieces < all do wanted -= 1 end
		while wanted < 3 and #shape.sets[DETAILS[wanted]].pieces < all do wanted += 1 end
		if shape.detail ~= DETAILS[wanted] then
			shape.detail = DETAILS[wanted]
			reveal(view, name)
		end
	end
end

-- Every bone rests with the axes of the creature, so the pose is its Transform as it is. Only the meshes that show are moved.
function CreatureMeshes.pose(view: View, pose: { [string]: CFrame })
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		for bone, list in shape.sets[shape.detail].bones do
			local cf = pose[bone]
			if cf then
				for _, one in list do one.Transform = cf end
			end
		end
	end
end

-- Puts the meshes where this client sees the creature: `origin` is the point its model was made about. The server's own place of the root stays as it is.
function CreatureMeshes.place(view: View, root: BasePart, origin: CFrame)
	local off = root.CFrame:Inverse() * origin
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		for _, piece in shape.sets[shape.detail].pieces do
			local weld, rest = piece:FindFirstChild("ToRoot"), piece:GetAttribute("Rest")
			if weld and weld:IsA("Weld") and typeof(rest) == "CFrame" then weld.C0 = off * rest end
		end
	end
end

-- Which shapes show (nil: all of them).
function CreatureMeshes.shape(view: View, on: { [string]: boolean }?)
	if view.on == on then return end
	view.on = on
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.tint(view: View, dark: number)
	if view.dark == dark then return end
	view.dark = dark
	for _, look in view.tints do
		local inst = look.inst :: any
		inst.Color = look.color:Lerp(Color3.new(), dark)
		if look.glow then inst.EmissiveStrength = look.glow * (1 - dark) end
	end
end

function CreatureMeshes.fade(view: View, faded: number)
	if view.faded == faded then return end
	view.faded = faded
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.drop(view: View)
	for _, link in view.links do link:Disconnect() end
	table.clear(view.links)
end

return CreatureMeshes
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreaturePoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how each creature of CreatureData looks at a moment on this client: from what the server says it does to its pose, its place and its shape.
-- Dependencies: the creatures' motion and rig modules, MotionMath, CreatureData.
-- Public: CreaturePoses[kind] = { Parts, new(seed) -> state, update(body, dt, since) -> pose, origin?, shapes?, dark?, fade?, event? }.
--
-- body (CreatureClient): model, root, state, own (a free table), prey (character?), ground(at, up) -> RaycastResult?. since: seconds since its mode began, by the server's clock.
-- origin: where the point is that the model was made about; shapes: which of its shapes show; dark, fade: 0 to 1; event: something that happens this once ("Stamp").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local CLINGER_RIG = require(ReplicatedStorage:WaitForChild("ClingerRig")) :: any
local KEEPER = require(ReplicatedStorage:WaitForChild("KeeperCrawl")) :: any
local KEEPER_RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local STOOPER = require(ReplicatedStorage:WaitForChild("StooperMotion")) :: any
local STOOPER_RIG = require(ReplicatedStorage:WaitForChild("StooperRig")) :: any
local ELDER = require(ReplicatedStorage:WaitForChild("ElderMotion")) :: any
local ELDER_RIG = require(ReplicatedStorage:WaitForChild("ElderRig")) :: any

local CreaturePoses: { [string]: any } = {}

---------------------------------------------------------------------------
-- The Clinger
---------------------------------------------------------------------------
local LEAP = CLINGER.Leap
local OWN = DATA.Kinds.Clinger.own
local CFG = {
	Feel = 0.95, Rays = 15, -- studs before and behind its middle where the ground is felt, times a second
	Roll = 26, -- radians a second the ball turns as it is thrown
	Ease = 14, -- how fast it settles on the ground again
}
local BODY, ROLLED = { Body = true }, { Rolled = true }
local FED_BODY, FED_ROLLED = { FedBody = true }, { FedRolled = true }

local Clinger = { Parts = CLINGER_RIG.Parts }

function Clinger.new(seed: number): any
	return CLINGER.new(CLINGER_RIG.Parts, seed)
end

local function attribute(body: any, name: string): CFrame?
	local v = body.model:GetAttribute(name)
	return if typeof(v) == "CFrame" then v else nil
end

-- Where it stands, upright on the ground, and the ground before and behind it.
local function standing(body: any, dt: number): (CFrame, any)
	local own, root = body.own, body.root
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	local at = root.Position
	own.felt = (own.felt or 1) + dt
	if own.felt >= 1 / CFG.Rays then
		own.felt = 0
		local heights, base = {}, body.lift
		for i = -1, 1 do
			local hit = body.ground(at + ahead * (i * CFG.Feel), 1.2)
			heights[i + 2] = if hit then hit.Position.Y - at.Y else -base
		end
		own.heights = heights
	end
	local h, ease = own.heights, 1 - math.exp(-CFG.Ease * dt)
	own.soft = own.soft or table.clone(h)
	for i = 1, 3 do own.soft[i] += (h[i] - own.soft[i]) * ease end
	local s = own.soft
	local origin = CFrame.lookAt(Vector3.zero, ahead) + at + Vector3.new(0, s[2], 0)
	local back, front = s[1] - s[2], s[3] - s[2]
	return origin, function(far: number): CFrame
		local rise = (if far > 0 then front else -back) / CFG.Feel
		return CFrame.new(0, rise * far, -far) * CFrame.Angles(math.atan(rise), 0, 0)
	end
end

local function part(char: Model?, name: string): BasePart?
	local found = char and char:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

function Clinger.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any)
	local own, state, model = body.own, body.state, body.model
	local mode = model:GetAttribute("Mode")
	local fed = model:GetAttribute("Fed") == true
	local dead = body.hum.Health <= 0
	local chest, hips, head = part(body.prey, "UpperTorso"), part(body.prey, "LowerTorso"), part(body.prey, "Head")
	local input: any = { fed = fed }
	local origin: CFrame
	if mode == "riding" and chest and hips then
		local back, ground = CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)
		origin = back
		-- it touched them a little before it was all the way there: the leap plays on to its end
		local leapt = if own.leapt then own.leapt + since else math.huge
		if leapt < LEAP.Land then
			local near = MM.smooth(math.clamp(since / math.max(LEAP.Land - own.leapt, 0.01), 0, 1))
			origin = CLINGER.leap(own.from, own.to:Lerp(back, near), leapt)
		end
		if own.mode ~= "riding" then CLINGER.carry(state, CFrame.identity, chest.CFrame) end
		input.on, input.ground = chest.CFrame, ground
		input.mode = if leapt < LEAP.Settled then "leaping" elseif since < OWN.Hold then "holding" else "feeding"
		input.since = leapt
		if head then input.head = origin:ToObjectSpace(head.CFrame) end
	elseif mode == "leaping" and attribute(body, "From") then
		local from = attribute(body, "From") :: CFrame
		local to = attribute(body, "To")
		if not to and chest and hips then to = (CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)) end
		own.from, own.to, own.leapt = from, to or from, since
		origin = CLINGER.leap(from, to or from, since)
		input.mode, input.since = "leaping", since
	elseif (mode == "thrown" or dead) and attribute(body, "From") and attribute(body, "To") then
		local from, to = attribute(body, "From") :: CFrame, attribute(body, "To") :: CFrame
		local span = (model:GetAttribute("Span") or 0.5) :: number
		local u = math.clamp(since / math.max(span, 0.01), 0, 1)
		origin = CLINGER.fall(from, to, u)
		own.turned = (own.turned or 0) + CFG.Roll * (1 - u) * (1 - u) * dt
		input.curl, input.spin = true, own.turned
	else
		local ground
		origin, ground = standing(body, dt)
		input.ground = ground
		if mode == "dazed" or mode == "rolling" then
			local last = own.last or origin
			local gone = last:PointToObjectSpace(origin.Position)
			own.turned = (own.turned or 0) + gone.Z / (if fed then CLINGER.Radius.Fed else CLINGER.Radius.Thin)
			input.curl, input.spin = true, own.turned
		elseif mode == "alert" then
			input.mode = "alert"
		else
			own.turned = 0
		end
	end
	if own.mode == "riding" and mode ~= "riding" and own.on then CLINGER.carry(state, own.on, CFrame.identity) end
	if head and input.mode ~= "holding" and input.mode ~= "feeding" then input.look = origin:PointToObjectSpace(head.Position) end
	if mode ~= "leaping" and mode ~= "riding" then own.leapt = nil end
	own.mode, own.last, own.on = mode, origin, input.on
	input.root = origin
	local pose, ball, full = CLINGER.update(state, dt, input)
	local shapes = if ball > 0 then (if full > 0 then FED_ROLLED else ROLLED) else (if full > 0 then FED_BODY else BODY)
	return pose, origin, shapes
end

CreaturePoses.Clinger = Clinger

---------------------------------------------------------------------------
-- The Hunters: the large ones on their legs. One way for all of them from the attributes to the input of their motion modules.
---------------------------------------------------------------------------
local HUNT = {
	Rays = 10, Ease = 5, -- times a second the ground is felt, how fast the body follows it
	Lean = 0.22, -- radians it leans along a slope at most
	Follow = 9, -- how fast its legs learn of a change of pace
	Fight = { alert = false, hunt = false, fight = true, strike = true, stunned = true },
	Hurt = 0.25, -- seconds a blow is felt
	Dying = { 2.6, 1.4 }, Dark = 0.85, -- seconds it goes dark, and then fades
}

-- Where it stands: level with the ground under it, leaning a little along a slope. `long`, `wide`: studs from its middle to where that is felt.
local function onGround(body: any, dt: number, long: number, wide: number): CFrame
	local own, root = body.own, body.root
	local look, at = root.CFrame.LookVector, root.Position
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	local side = Vector3.new(-ahead.Z, 0, ahead.X) -- to its right
	own.felt = (own.felt or 1) + dt
	if own.felt >= 1 / HUNT.Rays then
		own.felt = 0
		local function height(off: Vector3): number
			local hit = body.ground(at + off, 5)
			return if hit then hit.Position.Y - at.Y + body.lift else 0
		end
		local a, b, c, d = height(ahead * long), height(ahead * -long), height(side * wide), height(side * -wide)
		own.goal = { (a + b + c + d) / 4, math.clamp(math.atan2(a - b, 2 * long), -HUNT.Lean, HUNT.Lean), math.clamp(math.atan2(c - d, 2 * wide), -HUNT.Lean, HUNT.Lean) }
		own.lay = own.lay or table.clone(own.goal)
	end
	local ease = 1 - math.exp(-HUNT.Ease * dt)
	for i = 1, 3 do own.lay[i] += (own.goal[i] - own.lay[i]) * ease end
	local lay = own.lay
	return CFrame.lookAt(Vector3.zero, ahead) * CFrame.Angles(lay[2], 0, lay[3]) + at + Vector3.new(0, lay[1] - body.lift, 0)
end

type Hunted = { mode: string, fighting: boolean, look: Vector3?, walk: Vector3, turn: number, move: string?, frame: number?, hurt: boolean, dying: boolean }

local function hunter(kind: string, rig: any, motion: any, long: number, wide: number, new: (() -> any)?, play: (state: any, dt: number, origin: CFrame, h: Hunted) -> ({ [string]: CFrame }, number?, number?))
	local def = DATA.Kinds[kind]
	local height = CFrame.new(0, def.height, 0)
	local Look: any = { Parts = rig.Parts }

	function Look.new(seed: number): any
		return if new then new() else motion.new(rig.Parts, seed)
	end

	function Look.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?, string?)
		local own, model = body.own, body.model
		local mode = model:GetAttribute("Mode") :: string
		local dying = body.hum.Health <= 0
		local foot = onGround(body, dt, long, wide)
		-- how it goes over the ground, in its own axes
		local walk, turn = own.walk or Vector3.zero, own.turn or 0
		if own.foot then
			local way = foot:VectorToObjectSpace(foot.Position - own.foot.Position) / dt
			local _, about = own.foot:ToObjectSpace(foot):ToEulerAnglesYXZ()
			local ease = 1 - math.exp(-HUNT.Follow * dt)
			if way.Magnitude < 60 then walk = walk:Lerp(Vector3.new(way.X, 0, way.Z), ease) end
			turn += (about / dt - turn) * ease
		end
		own.foot, own.walk, own.turn = foot, walk, turn
		-- the attack goes on to its end when the next thing has begun, unless it was broken off
		local at = model:GetAttribute("At")
		if mode == "strike" and at ~= own.struckAt then
			own.struckAt, own.move, own.frame, own.stamped = at, model:GetAttribute("Move"), 0, false
		elseif dying or mode == "stunned" then
			own.move = nil
		end
		if own.move then
			own.frame = if mode == "strike" then math.max(own.frame, since * 60) else own.frame + dt * 60
			if own.frame > motion.Moves[own.move].frames then own.move = nil end
		end
		local event = nil
		if own.move == "Stamp" and not own.stamped and own.frame >= motion.Moves.Stamp.hit[1] then own.stamped, event = true, "Stamp" end
		-- a blow it has just felt
		local health = body.hum.Health
		if health < (own.health or health) - 0.5 then own.hurt = HUNT.Hurt end
		own.health, own.hurt = health, math.max(0, (own.hurt or 0) - dt)
		local head = part(body.prey, "Head")
		local origin = foot * height
		local pose, dark, fade = play(body.state, dt, origin, {
			mode = mode, fighting = HUNT.Fight[mode] == true and not dying, look = if head and not dying then head.Position else nil,
			walk = walk, turn = turn, move = own.move, frame = own.frame, hurt = own.hurt > 0 or mode == "stunned", dying = dying,
		})
		if dying and not dark then
			own.gone = (own.gone or 0) + dt
			dark = HUNT.Dark * MM.smooth(math.min(1, own.gone / HUNT.Dying[1]))
			fade = MM.smooth(math.clamp((own.gone - HUNT.Dying[1]) / HUNT.Dying[2], 0, 1))
		end
		return pose, origin, nil, dark, fade, event
	end
	return Look
end

local function seen(origin: CFrame, look: Vector3?): Vector3?
	return look and origin:PointToObjectSpace(look)
end

CreaturePoses.Keeper = hunter("Keeper", KEEPER_RIG, KEEPER, 2.5, 1.5, nil, function(state, dt, origin, h)
	return (KEEPER.update(state, dt, { root = origin, look = h.look, up = h.fighting, move = h.move, frame = h.frame, hurt = h.hurt }))
end)

CreaturePoses.Stooper = hunter("Stooper", STOOPER_RIG, STOOPER, 9, 6, function()
	local state = STOOPER.new(STOOPER_RIG.Parts)
	for name in state.free do state.free[name] = STOOPER.ReleaseSeconds end -- it holds nobody
	return state
end, function(state, dt, origin, h)
	local pose = STOOPER.update(state, dt, {
		mode = if h.dying then "letting_go" elseif h.fighting or h.move then "fighting" else "walking", loose = true,
		look = seen(origin, h.look), walk = h.walk, turn = h.turn, move = h.move, frame = h.frame, aim = 0,
	})
	return pose, if h.dying then state.dark else nil, if h.dying then state.fade else nil
end)

CreaturePoses.ElderMind = hunter("ElderMind", ELDER_RIG, ELDER, 18, 12, nil, function(state, dt, origin, h)
	return (ELDER.update(state, dt, { mode = if h.fighting then "fighting" else "still", walk = h.walk, turn = h.turn, look = seen(origin, h.look), move = h.move, frame = h.frame }))
end)

return CreaturePoses
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreatureDust', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the ring of dust a stamp sends out over the ground. It is what the players jump over, so it shows on every quality level and where the server says it is.
-- Dependencies: ObjectPool, QualityService, CreatureData.Ring, StrikeData (the dust picture), ElysiumTheme.
-- Public: ring(at): at = the spot on the ground it runs out from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RING = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).Ring
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Puffs = { [0] = 40, 60, 90, 120 }, -- per quality level
	Size = { 2.2, 5.5 }, Alpha = { 0.35, 1 }, Tint = 0.5,
	Spare = 2, -- emitters kept for the next one
}

-- A particle that begins this fast and loses half its speed `Halves` times a second runs `Far` studs in `Seconds`, as CreatureData.ringAt says.
local SPEED = RING.Far * RING.Halves * math.log(2) / (1 - 2 ^ (-RING.Halves * RING.Seconds))

local pool = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency = "StampRing", true, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Size = Vector3.new(2 * RING.From, 0.4, 2 * RING.From)
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled = "Dust", false
	dust.Texture = "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Shape, dust.ShapeStyle, dust.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
	dust.ShapePartial = 1
	dust.Speed, dust.Drag, dust.Lifetime = NumberRange.new(SPEED), RING.Halves, NumberRange.new(RING.Seconds)
	dust.SpreadAngle, dust.Rotation, dust.RotSpeed = Vector2.new(0, 0), NumberRange.new(0, 360), NumberRange.new(-40, 40)
	dust.Size = NumberSequence.new(CFG.Size[1], CFG.Size[2])
	dust.Transparency = NumberSequence.new(CFG.Alpha[1], CFG.Alpha[2])
	dust.Color = ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, CFG.Tint))
	dust.LightInfluence = 1
	dust.Parent = part
	return part
end, CFG.Spare)

local CreatureDust = {}

function CreatureDust.ring(at: CFrame)
	local part = pool:take() :: Part
	part.CFrame = at * CFrame.new(0, 0.6, 0)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust:Emit(CFG.Puffs[QualityService.GetLevel()] or CFG.Puffs[3])
	task.delay(RING.Seconds + 0.2, function() pool:give(part) end)
end

return CreatureDust
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoneRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the bones of a creature that is moved by code: puts each where its parent carries it, and keeps the springs its parts follow.
-- Dependencies: MotionMath.
-- Public: new(parts) -> rig; place, stand, tilt (one bone); soft, swung (a named value that follows); bounded; carry (how far a bone has gone from rest); hold (a chain whose end stays put).
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

local BoneRig = {}

-- pivot: studs from the root, at rest; every bone rests unrotated.
export type Part = { parent: string?, pivot: Vector3, centre: Vector3, hinge: Vector3? }
export type Rig = {
	parts: { [string]: Part },
	pose: { [string]: CFrame }, -- how each bone is turned from rest: exactly a Bone's Transform
	world: { [string]: CFrame }, -- where it then is, in the axes of the root
	offsets: { [string]: Vector3 }, seated: { [string]: CFrame }, -- from the parent's pivot to its own
	springs: { [string]: { x: number, v: number } },
	limbs: { [string]: any },
}

local STAY = CFrame.new()
BoneRig.Stay = STAY -- "as at rest", for place

function BoneRig.new(parts: { [string]: Part }): Rig
	local rig: Rig = { parts = parts, pose = {}, world = {}, offsets = {}, seated = {}, springs = {}, limbs = {} }
	for name, part in parts do
		rig.pose[name] = STAY
		if part.parent then
			rig.offsets[name] = part.pivot - parts[part.parent].pivot
			rig.seated[name] = CFrame.new(rig.offsets[name])
		end
	end
	return rig
end

local function spring(rig: Rig, name: string, goal: number): any
	local s = rig.springs[name]
	if not s then
		s = { x = goal, v = 0 }
		rig.springs[name] = s
	end
	return s
end

-- A named value that comes after `goal`, without a jerk.
function BoneRig.soft(rig: Rig, name: string, goal: number, speed: number, dt: number): number
	local s = spring(rig, name, goal)
	if math.abs(s.x - goal) < 1e-4 and math.abs(s.v) < 1e-3 then -- it is there: what only it moves need not be worked out
		s.x, s.v = goal, 0
		return goal
	end
	return MM.follow(s, goal, speed, dt)
end

-- The same, but it swings past and comes back (damp below 1): what hangs or drags behind.
function BoneRig.swung(rig: Rig, name: string, goal: number, speed: number, damp: number, dt: number): number
	local s = spring(rig, name, goal)
	for _ = 1, if dt > 0.03 then 3 else 1 do
		local h = if dt > 0.03 then dt / 3 else dt
		s.v += (speed * speed * (goal - s.x) - 2 * damp * speed * s.v) * h
		s.x += s.v * h
	end
	return s.x
end

-- No more than `most` either way, and softly: near it, it only comes closer.
function BoneRig.bounded(x: number, most: number): number
	return x / math.sqrt(1 + (x / most) ^ 2)
end

-- Puts a bone where its parent carries it, turned by `turn` (its own Transform), and keeps where that is.
function BoneRig.place(rig: Rig, name: string, turn: CFrame)
	local part = rig.parts[name]
	if not part then return end
	local up = part.parent
	local base = if up then rig.world[up] * rig.seated[name] else CFrame.new(part.pivot)
	rig.pose[name] = turn
	rig.world[name] = if turn == STAY then base else base * turn
end

-- The same for a bone that carries nothing (skin, folds, plates, tips): nobody asks where it is, and there are over a hundred.
function BoneRig.tilt(rig: Rig, name: string, turn: CFrame)
	if rig.parts[name] then rig.pose[name] = turn end
end

-- The same as place, but `turn` is how it must stand in the axes of the root.
function BoneRig.stand(rig: Rig, name: string, turn: CFrame)
	local up = (rig.parts[name] :: Part).parent :: string
	BoneRig.place(rig, name, rig.world[up]:ToObjectSpace(turn).Rotation)
end

-- Where a bone's skin has gone from rest: times a point at rest (from the root), that is where the point is now.
function BoneRig.carry(rig: Rig, name: string): CFrame
	return rig.world[name] * CFrame.new(-rig.parts[name].pivot)
end

-- A chain whose end stays put: `first` starts at its joint, `second` halfway, and `last` is at `to`, turned as `way`.
-- `knee` turns the side it bends to; it only matters where the limb is nearly straight along it.
-- `taut`: the share of its length from which it straightens more and more slowly; `give`, 0 to 1: how much of that, so the limb never snaps tight.
function BoneRig.hold(rig: Rig, names: { string }, first: number, second: number, last: number, to: Vector3, way: CFrame, roll: number, knee: CFrame?, taut: number?, give: number?)
	local parts = rig.parts
	local up = parts[names[first]].parent :: string
	local held = rig.world[up]
	local from = held * rig.offsets[names[first]]
	local limb = rig.limbs[names[first]]
	if not limb then
		limb = MM.limb(parts[names[first]].pivot, parts[names[second]].pivot, parts[names[last]].pivot)
		rig.limbs[names[first]] = limb
	end
	if taut then
		local far, tight = (to - from).Magnitude, limb.l1 + limb.l2
		local easy = taut * tight
		if far > easy then
			local room = tight - easy
			local short = easy + room * (1 - math.exp((easy - far) / room))
			to = to:Lerp(from + (to - from) * (short / far), give or 1)
		end
	end
	local one, two = MM.bend(limb, from, to, if knee then held.Rotation * knee else held, roll)
	for k, name in names do
		if k == last then BoneRig.stand(rig, name, way) elseif k == second then BoneRig.stand(rig, name, two) elseif k == first then BoneRig.stand(rig, name, one)
		else BoneRig.place(rig, name, STAY) end -- as the piece before it
	end
end

return BoneRig
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.LegGait', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a creature with many legs puts its feet: one that is down stays exactly where it is on the ground, however the body moves.
-- Dependencies: MotionMath.
-- Public: leg(names, side, fore, phase) -> leg; step(leg, to, long, high); tread(state, cfg, velocity, turn, lying, dt) -> side, fore, up.
--
-- state: legs, stride, parts (name -> { pivot, centre }). cfg: Stride, Air, Pace, WalkHigh, StepHigh, Middle, Far (studs a foot may stay behind; none: as far as it goes), Frozen (no foot sets off), Settle (seconds a step takes when it stands); and for whoever lies in the way Beside, OverHigh, Careful.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

local LegGait = {}

export type Leg = { -- at: the foot, from its place at rest; spot: where it likes to stand; a step goes from -> to in `long` seconds, `high` studs up
	names: { string }, side: number, fore: number, phase: number, stepped: boolean,
	at: Vector3, spot: Vector3, from: Vector3, to: Vector3, since: number, long: number, high: number, up: number,
	within: number?, -- studs a foot may stay behind towards the middle, before what hangs there: then it steps, and never lands further in than half of that
	lean: number, -- with `within`: studs that part of the body itself hangs over towards this foot
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function LegGait.leg(names: { string }, side: number, fore: number, phase: number): Leg
	local none = Vector3.new()
	return { names = names, side = side, fore = fore, phase = phase, stepped = false, at = none, spot = none, from = none, to = none, lean = 0, since = 1, long = 1, high = 0, up = 0 }
end

function LegGait.step(leg: Leg, to: Vector3, long: number, high: number)
	leg.from, leg.to, leg.since, leg.long, leg.high = leg.at, to, 0, long, high
end

-- A step on the way: `high`, and where it lands, once whoever lies there is taken into account. `over`: how far the ground goes by meanwhile.
local function clear(cfg: any, foot: Vector3, from: Vector3, to: Vector3, over: Vector3, high: number, lying: { Vector3 }?): (Vector3, number)
	if not lying then return to, high end
	local a, b = flat(foot + from), flat(foot + to + over)
	for _ = 1, 2 do -- out of the way of one body may be into the next
		for _, body in lying do
			local off = b - flat(body)
			if off.Magnitude < cfg.Beside then
				local out = if off.Magnitude > 0.05 then off.Unit else Vector3.new(math.sign(foot.X), 0, 0)
				b = flat(body) + out * cfg.Beside
			end
		end
	end
	local way = b - a
	for _, body in lying do
		local u = math.clamp((flat(body) - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
		if (a + way * u - flat(body)).Magnitude < cfg.Beside + 0.4 then high = cfg.OverHigh end
	end
	return b - flat(foot) - over, high
end

-- velocity: studs a second the body goes over the ground, in its own axes. Returns which side is up, which end (front more), and how many legs.
function LegGait.tread(state: any, cfg: any, velocity: Vector3, turn: number, lying: { Vector3 }?, dt: number): (number, number, number)
	local speed = velocity.Magnitude + 6 * math.abs(turn)
	local pace = math.clamp(cfg.Stride / math.max((1 - cfg.Air) * speed, 0.01), cfg.Pace[1], cfg.Pace[2])
	local walking = speed > 0.3
	if walking then state.stride += dt / pace end
	local lifted, side, fore, up = false, 0, 0, 0
	for _, leg in state.legs do if leg.since < 0.6 * leg.long then lifted = true end end
	for _, leg in state.legs do
		local home = state.parts[leg.names[4]].centre
		local over = velocity + Vector3.new(0, turn, 0):Cross(flat(home - Vector3.new(0, 0, cfg.Middle)))
		local moved = (over + Vector3.new(0, turn, 0):Cross(leg.at)) * dt -- where the foot is now, the ground goes by a little differently
		if leg.since >= leg.long then
			local phase = (state.stride + leg.phase) % 1
			if phase >= cfg.Air then leg.stepped = false end
			local left = cfg.Far and (-flat(leg.at):Dot(velocity) / math.max(speed, 0.01) > cfg.Far or flat(leg.at).Magnitude > 1.2 * cfg.Far) -- as it sets off: left too far behind to wait for its turn
			if leg.within and leg.lean - leg.side * leg.at.X > leg.within then left = true end
			if walking and (left or phase < cfg.Air and not leg.stepped) then
				leg.stepped = true
				local long = cfg.Air * pace
				local to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - cfg.Air) * pace), over * long, cfg.WalkHigh * math.min(1, speed / 2), lying)
				if high > cfg.WalkHigh then -- a careful step takes longer
					long *= cfg.Careful
					to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - cfg.Air) * pace), over * long, high, lying)
				end
				if leg.within then to += Vector3.new(leg.side * math.max(0, leg.lean - leg.side * to.X - 0.5 * leg.within), 0, 0) end
				LegGait.step(leg, to, long, high)
			elseif not walking and not cfg.Frozen and (left or not lifted) and (leg.at - leg.spot).Magnitude > 0.25 then
				lifted = true
				local to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, leg.spot, Vector3.new(), cfg.StepHigh, lying)
				if (leg.at - to).Magnitude > 0.25 then LegGait.step(leg, to, cfg.Settle or 0.8, high) end
			end
		end
		if leg.since < leg.long then
			leg.since = math.min(leg.since + dt, leg.long)
			leg.from -= moved -- both ends of a step are places on the ground
			local tall = leg.high > cfg.WalkHigh -- up first, then across, then down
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

return LegGait
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperCrawl', class = 'ModuleScript', source = [=[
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
	Floor = 0.16, -- studs the long arms stay above the ground
}
-- Its attacks. Each builds up all the way to the strike, first fast, then slower and tighter; the strike runs from the tail through the back
-- into the arm; the arm swings past, and settles into whatever comes next. arm: +1, -1 or 0 (both); turn: which way the body winds up, and how far; next: from here on another attack may begin. keys: when the first piece of the arm is
-- where (the last one is there 6 x CFG.Whip frames later); body: frame, drawn back (above 0) or thrown forward (below), wound up to the side, raised.
type Move = { frames: number, hit: { number }, next: number, arm: number, turn: number, strike: number, keys: { any }, body: { { number } } }
local MOVES: { [string]: Move } = {
	Lash = { -- the arm goes down and back, up behind it and over its head: a full circle, down on whoever stands before it
		frames = 128, hit = { 64, 76 }, next = 88, arm = 1, turn = -1, strike = 46,
		keys = { { at = 0 }, { at = 13, to = "Gather" }, { at = 27, to = "Rear" }, { at = 46, to = "Cock" }, { at = 53, to = "Over" }, { at = 60, to = "Hit" }, { at = 68, to = "Past" }, { at = 84, to = "Spent" }, { at = 118 } },
		body = { { 0, 0, 0, 0 }, { 15, 0.55, 0.4, 0.2 }, { 30, 0.92, 0.85, 0.8 }, { 44, 1.12, 1.1, 1 }, { 57, -0.85, -0.6, 0 }, { 66, -1.12, -1, -0.6 }, { 80, -0.72, -0.7, -0.3 }, { 100, -0.15, -0.15, 0 }, { 118, 0, 0, 0 } },
	},
	Sweep = { -- it sinks and turns away, the arm far out behind it; then all of it unwinds, and the arm comes round at hip height
		frames = 134, hit = { 66, 82 }, next = 94, arm = -1, turn = 1.4, strike = 50,
		keys = { { at = 0 }, { at = 12, to = "Slip" }, { at = 28, to = "Out" }, { at = 50, to = "Behind" }, { at = 57, to = "Side" }, { at = 64, to = "Front" }, { at = 72, to = "Cross" }, { at = 88, to = "Loose" }, { at = 124 } },
		body = { { 0, 0, 0, 0 }, { 16, 0.4, 0.55, -0.4 }, { 32, 0.72, 0.95, -0.8 }, { 48, 0.85, 1.15, -1 }, { 61, -0.45, -0.5, -0.6 }, { 71, -0.8, -1.1, -0.5 }, { 86, -0.5, -0.75, -0.2 }, { 106, -0.1, -0.15, 0 }, { 124, 0, 0, 0 } },
	},
	Embrace = { -- both arms open like wings as it goes up to its full height; then it falls forward and they close from both sides
		frames = 158, hit = { 82, 96 }, next = 116, arm = 0, turn = 0, strike = 64,
		keys = { { at = 0 }, { at = 14, to = "Fold" }, { at = 34, to = "Wings" }, { at = 64, to = "High" }, { at = 72, to = "Open" }, { at = 80, to = "Clasp" }, { at = 89, to = "Close" }, { at = 108, to = "Spent" }, { at = 146 } },
		body = { { 0, 0, 0, 0 }, { 14, -0.12, 0, -0.5 }, { 38, 0.9, 0, 0.8 }, { 62, 1.2, 0, 1.2 }, { 77, -0.9, 0, 0 }, { 87, -1.2, 0, -0.7 }, { 104, -0.8, 0, -0.4 }, { 128, -0.15, 0, 0 }, { 146, 0, 0, 0 } },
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
	Clasp = FLOW.shape({ { 0.85, 0, -0.5 }, { 0.75, 0, -0.65 }, { 0.6, -0.1, -0.8 }, { 0.45, -0.15, -0.9 }, { 0.3, -0.15, -0.95 }, { 0.15, -0.1, -1 }, { 0, -0.1, -1 } }),
	Close = FLOW.shape({ { 0.85, -0.15, -0.5 }, { 0.7, -0.2, -0.7 }, { 0.4, -0.35, -0.85 }, { 0.05, -0.4, -0.9 }, { -0.25, -0.35, -0.9 }, { -0.45, -0.25, -0.85 }, { -0.5, -0.15, -0.85 } }),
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
	local gape = wind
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
	for _, name in SPINE do
		local part = parts[name]
		local up = if name == "Trunk" then nil else part.parent
		local low = if up then lie[up]:Inverse() * lie[name] else lie[name]
		local tall = (if name == "Head" then CFrame.Angles(0, rad(extra.N[2] + 0), 0) else from[name].Rotation) * CFrame.Angles(rad(rears[name] or 0), 0, 0)
		local late = (CFG.Late :: any)[name]
		local goes = flow("flow" .. name, late, 2)
		local lean = if goes > 0 then (CFG.Draw :: any)[name] * goes else -(CFG.Throw :: any)[name] * goes
		local wind = (CFG.Wind :: any)[name] * flow("flowSide" .. name, late, 3)
		local weave = (CFG.Weave :: any)[name] * sways
		tall *= CFrame.Angles(rad(lean + 0.4 * weave * sin(2 * t * 2 * pi / CFG.WeaveTime - (CFG.Late :: any)[name] * 0.3)), rad(wind), rad(weave * sin(t * 2 * pi / CFG.WeaveTime - (CFG.Late :: any)[name] * 0.3)))
		local now = low:Lerp(tall, ups[name])
		if up then
			pose[name] = now
			world[name] = world[up] * CFrame.new(part.pivot - parts[up].pivot) * now
		else
			pose[name] = now + (at - part.pivot)
			world[name] = now + at
		end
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StooperFalls', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how each of the Stooper's three sleepers goes down: onto its knees, over, and asleep on the ground.
-- Dependencies: none. Made by tools/stooper/lay.py (change the poses there, never here); read by StooperMotion.
-- Public: Rate (samples a second), Held (seconds the head is held), Channels (their order), per sleeper Turns (tenths of a degree, added to the standing pose),
-- Hips and Head (thousandths of a stud from where they are when it stands, in its own axes).
return {
	Rate = 15,
	Held = 3.6,
	Channels = { "tilt", "twist", "pitch", "yaw", "Wx", "Wy", "Wz", "Nx", "Ny", "Nz", "RSx", "RSz", "LSx", "LSz", "REx", "LEx", "RHx", "RHz", "LHx", "LHz", "RKx", "LKx", "RAx", "LAx" },
	Middle = {
		Turns = {
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, 0, 1, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -2, 3, 0, 1, -3, 0, 5, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -8, 9, 1, 3, -12, -1, 19, 1 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -20, 22, 2, 8, -31, -3, 49, 2 },
			{ 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, -35, 41, 4, 13, -60, -7, 92, 5 },
			{ 0, 0, 0, 0, -2, 0, 0, 2, 0, 0, 1, 0, 0, 0, 1, 1, -48, 58, 7, 16, -94, -14, 138, 8 },
			{ 0, 0, 0, 0, -3, 0, 0, 3, 0, 0, 2, 0, 0, 0, 1, 1, -52, 69, 12, 18, -125, -25, 174, 14 },
			{ 0, 0, 0, 0, -5, 0, 0, 5, 0, 0, 4, 0, 0, 0, 2, 2, -44, 73, 19, 19, -153, -40, 193, 21 },
			{ 0, 0, 0, 1, -7, 0, 0, 7, 0, 0, 6, 0, 0, 0, 3, 3, -26, 73, 28, 19, -179, -59, 201, 31 },
			{ 0, 0, 0, 1, -10, 0, 0, 10, 0, -1, 8, 0, 1, 0, 4, 4, -3, 71, 40, 20, -207, -83, 206, 43 },
			{ 1, 0, 0, 1, -13, 0, 0, 13, 0, -1, 11, 0, 1, 0, 5, 5, 24, 69, 55, 21, -239, -111, 211, 56 },
			{ 1, 0, 0, 2, -16, 0, 0, 16, 0, -1, 15, 0, 1, 0, 7, 7, 52, 67, 71, 21, -275, -141, 217, 71 },
			{ 1, 0, 0, 2, -18, 0, -1, 18, 0, -1, 19, 0, 1, 0, 9, 9, 82, 65, 89, 21, -313, -175, 225, 86 },
			{ 1, 0, 0, 3, -21, 0, -1, 21, 0, -2, 24, 0, 2, 0, 11, 11, 112, 63, 108, 21, -352, -210, 233, 102 },
			{ 1, 0, 0, 3, -24, 0, -1, 24, 0, -2, 29, 0, 2, 0, 13, 13, 141, 62, 127, 22, -392, -245, 240, 118 },
			{ 2, 0, 0, 4, -26, 0, -1, 26, 0, -2, 35, 0, 3, 0, 16, 16, 169, 59, 147, 22, -432, -279, 245, 132 },
			{ 2, 0, 0, 5, -29, 0, -1, 29, 0, -3, 41, 0, 3, 0, 18, 18, 194, 57, 168, 22, -471, -313, 249, 145 },
			{ 3, 0, 0, 5, -31, 0, -1, 31, 0, -3, 48, 0, 4, 0, 21, 21, 214, 54, 187, 21, -511, -347, 251, 159 },
			{ 3, 0, 0, 6, -33, 0, -2, 33, 0, -4, 55, 0, 5, 0, 24, 24, 230, 51, 205, 19, -553, -381, 249, 175 },
			{ 3, 0, 0, 7, -35, 0, -2, 35, 0, -4, 63, 0, 5, 0, 27, 27, 244, 44, 218, 14, -597, -416, 240, 196 },
			{ 4, 0, 0, 8, -37, 0, -2, 37, 1, -5, 71, 0, 6, 0, 31, 31, 255, 35, 227, 7, -645, -453, 220, 218 },
			{ 4, 0, 0, 9, -40, 0, -2, 40, 1, -5, 80, 0, 7, 0, 34, 34, 262, 25, 236, 0, -695, -490, 189, 236 },
			{ 5, 0, 0, 11, -42, 0, -3, 42, 1, -6, 89, 0, 8, 0, 38, 38, 264, 19, 248, -4, -745, -527, 151, 247 },
			{ 6, 0, 0, 12, -44, 0, -3, 44, 1, -7, 98, 0, 9, 0, 41, 41, 262, 16, 262, -5, -792, -566, 108, 253 },
			{ 6, 0, 0, 13, -45, 0, -3, 45, 1, -8, 108, 0, 10, 0, 45, 45, 257, 15, 278, -6, -838, -604, 64, 257 },
			{ 7, 0, 0, 14, -47, 0, -4, 47, 1, -8, 118, 0, 11, 0, 48, 48, 250, 15, 293, -6, -879, -642, 19, 261 },
			{ 8, 0, 0, 16, -48, 0, -4, 48, 1, -9, 128, 0, 12, 0, 52, 52, 242, 16, 307, -6, -917, -678, -24, 264 },
			{ 9, 0, 0, 18, -49, 0, -4, 49, 1, -10, 138, 0, 13, 0, 56, 56, 233, 17, 320, -6, -949, -711, -65, 267 },
			{ 10, 0, 0, 19, -49, 0, -5, 49, 1, -11, 149, 0, 14, 0, 60, 60, 224, 18, 330, -6, -974, -742, -103, 269 },
			{ 11, 0, 0, 21, -49, 0, -5, 49, 1, -12, 160, 0, 16, 0, 63, 63, 215, 21, 335, -6, -992, -774, -138, 267 },
			{ 12, 0, 0, 23, -49, 0, -6, 49, 2, -13, 171, 0, 17, 0, 67, 67, 207, 26, 327, -2, -1001, -813, -170, 251 },
			{ 13, 0, 0, 25, -48, 0, -6, 49, 2, -14, 182, 0, 19, 0, 70, 70, 201, 33, 303, 5, -1001, -866, -200, 210 },
			{ 14, 0, 0, 27, -47, 0, -7, 48, 2, -15, 194, 0, 20, 0, 74, 74, 194, 41, 267, 12, -997, -923, -227, 139 },
			{ 15, 0, 0, 29, -46, 0, -7, 47, 2, -16, 205, 0, 22, 0, 77, 77, 185, 44, 233, 14, -995, -969, -251, 49 },
			{ 16, 0, 0, 31, -45, 0, -8, 46, 2, -17, 217, 0, 24, 0, 80, 80, 172, 44, 210, 12, -997, -995, -271, -42 },
			{ 17, 0, 0, 33, -43, 0, -8, 45, 2, -18, 229, 0, 25, 0, 84, 84, 158, 41, 197, 6, -1001, -1006, -289, -120 },
			{ 19, 0, 0, 36, -42, 0, -9, 44, 3, -19, 240, 0, 27, 0, 87, 87, 145, 38, 187, 1, -1003, -1012, -305, -182 },
			{ 20, 0, 0, 38, -41, 0, -10, 43, 3, -21, 252, 0, 29, 0, 89, 89, 134, 37, 177, -3, -1004, -1017, -319, -230 },
			{ 22, 0, 0, 41, -41, 0, -10, 41, 3, -22, 264, 0, 31, 0, 92, 92, 124, 36, 169, -6, -1003, -1022, -330, -268 },
			{ 23, 0, 0, 44, -41, 0, -11, 40, 3, -23, 276, 0, 33, 0, 95, 95, 117, 37, 161, -9, -1003, -1027, -339, -296 },
			{ 25, 0, 0, 46, -42, 0, -12, 39, 3, -25, 288, 0, 35, 0, 97, 97, 112, 37, 155, -11, -1003, -1032, -345, -316 },
			{ 27, 0, 0, 49, -43, 0, -12, 38, 4, -26, 299, 0, 38, 0, 99, 99, 108, 38, 150, -12, -1003, -1037, -350, -330 },
			{ 28, 0, 0, 52, -46, 0, -13, 37, 4, -28, 311, 0, 40, 0, 102, 102, 106, 39, 148, -14, -1004, -1040, -353, -340 },
			{ 30, 0, 0, 56, -48, 0, -14, 35, 4, -29, 323, 0, 42, 0, 104, 104, 105, 41, 146, -15, -1005, -1044, -356, -347 },
			{ 32, 0, 0, 59, -52, 0, -15, 34, 4, -31, 334, 0, 45, 0, 106, 106, 105, 42, 146, -16, -1007, -1046, -357, -351 },
			{ 34, 0, 0, 62, -55, 0, -16, 33, 5, -33, 346, 0, 47, 0, 108, 108, 105, 44, 146, -17, -1010, -1049, -358, -354 },
			{ 36, 0, 0, 66, -58, 0, -17, 31, 5, -34, 357, 0, 50, 0, 110, 110, 106, 45, 146, -18, -1013, -1051, -359, -356 },
			{ 39, 0, 0, 69, -62, 0, -17, 29, 5, -36, 368, 0, 52, 0, 112, 112, 107, 47, 148, -20, -1016, -1053, -359, -357 },
			{ 41, 0, 0, 73, -64, 0, -18, 27, 6, -38, 378, 0, 55, 0, 114, 114, 109, 49, 149, -21, -1019, -1055, -359, -358 },
			{ 43, 0, 0, 77, -67, 0, -19, 25, 6, -40, 389, 0, 58, 0, 116, 116, 111, 50, 151, -22, -1021, -1056, -360, -359 },
			{ 46, 0, 0, 81, -68, 0, -20, 22, 6, -41, 398, 0, 61, 0, 117, 117, 113, 52, 153, -23, -1023, -1057, -360, -359 },
			{ 48, 0, 0, 85, -70, 0, -21, 19, 6, -44, 410, 0, 64, 0, 118, 118, 115, 53, 155, -24, -1026, -1058, -360, -359 },
			{ 51, 0, 0, 89, -69, 0, -22, 17, 7, -44, 413, 0, 65, 0, 118, 118, 116, 54, 156, -25, -1026, -1058, -360, -359 },
			{ 53, 0, 0, 94, -69, 0, -23, 14, 7, -44, 417, 0, 66, 0, 118, 118, 118, 55, 158, -25, -1027, -1059, -359, -359 },
			{ 56, 0, 0, 98, -67, 0, -25, 10, 8, -45, 421, 0, 68, 0, 118, 118, 119, 55, 160, -26, -1027, -1059, -359, -358 },
			{ 59, 0, 0, 103, -65, 0, -26, 4, 8, -46, 426, 0, 70, 0, 118, 118, 121, 56, 162, -27, -1027, -1058, -358, -357 },
			{ 62, 0, 0, 108, -63, 0, -27, -4, 8, -47, 431, 0, 72, 0, 118, 118, 124, 57, 165, -28, -1027, -1058, -357, -356 },
			{ 66, 0, 0, 113, -61, 0, -28, -13, 9, -48, 436, 0, 74, 0, 117, 118, 127, 58, 169, -29, -1026, -1057, -355, -354 },
			{ 71, 0, 0, 119, -58, 0, -30, -22, 9, -49, 441, 0, 76, 0, 117, 117, 131, 59, 174, -30, -1026, -1057, -353, -352 },
			{ 82, 0, 0, 129, -54, 0, -33, -30, 10, -51, 447, 0, 79, 0, 116, 117, 136, 60, 179, -31, -1025, -1056, -350, -349 },
			{ 103, 0, 0, 146, -51, 0, -38, -37, 10, -53, 452, 0, 81, 0, 115, 116, 141, 61, 185, -32, -1023, -1054, -347, -345 },
			{ 135, 0, 0, 170, -47, 0, -45, -42, 10, -56, 458, 0, 84, 0, 113, 115, 147, 62, 193, -33, -1022, -1052, -344, -341 },
			{ 177, 0, 0, 198, -44, 0, -51, -46, 11, -59, 463, 0, 87, 0, 112, 114, 154, 63, 201, -34, -1020, -1050, -340, -337 },
			{ 226, 0, 0, 228, -40, 0, -56, -47, 11, -63, 468, 0, 90, 0, 110, 113, 163, 65, 211, -36, -1017, -1047, -335, -332 },
			{ 284, 0, 0, 257, -36, 0, -59, -47, 12, -67, 473, 0, 93, 1, 108, 111, 173, 66, 222, -37, -1014, -1044, -331, -326 },
			{ 353, 0, 0, 286, -32, 0, -59, -45, 12, -70, 478, 0, 97, 2, 106, 110, 186, 67, 235, -39, -1010, -1040, -325, -320 },
			{ 432, 0, 0, 316, -28, 0, -58, -41, 13, -72, 482, 0, 100, 5, 104, 108, 202, 68, 252, -40, -1005, -1036, -320, -314 },
			{ 510, 0, 0, 345, -24, 0, -56, -35, 14, -72, 486, 0, 104, 10, 102, 106, 223, 69, 272, -42, -1000, -1031, -314, -308 },
			{ 576, 1, 0, 371, -20, 0, -53, -27, 14, -71, 490, 0, 108, 14, 100, 105, 247, 71, 296, -43, -994, -1025, -309, -301 },
			{ 626, 2, 0, 395, -17, 0, -48, -18, 15, -68, 493, -6, 112, 19, 98, 103, 274, 76, 323, -45, -987, -1019, -303, -294 },
			{ 665, 6, 0, 417, -14, 0, -43, -7, 15, -64, 498, -21, 118, 22, 98, 101, 299, 88, 354, -47, -980, -1011, -299, -287 },
			{ 694, 16, 0, 438, -11, 0, -35, 9, 16, -58, 504, -48, 125, 24, 93, 99, 322, 92, 388, -49, -974, -1002, -294, -280 },
			{ 716, 39, 0, 462, -8, 0, -23, 42, 16, -52, 512, -75, 134, 25, 54, 96, 336, 81, 420, -51, -975, -989, -295, -274 },
			{ 733, 89, 0, 485, -5, 0, -10, 94, 17, -46, 506, -67, 145, 24, -32, 94, 341, 84, 450, -53, -1019, -972, -330, -267 },
			{ 751, 171, 0, 504, -3, 0, -3, 140, 18, -29, 517, -124, 156, 22, -107, 92, 397, 105, 475, -55, -1161, -951, -379, -261 },
			{ 771, 278, 0, 518, -2, 0, 0, 148, 18, 4, 543, -320, 165, 19, -195, 90, 534, 105, 496, -57, -1311, -927, -365, -254 },
			{ 792, 391, 0, 530, -1, 0, 0, 123, 19, 34, 494, -409, 172, 14, -344, 88, 607, 44, 512, -59, -1193, -903, -292, -249 },
			{ 811, 492, 0, 541, 0, 0, 0, 80, 21, 38, 412, -376, 177, 5, -452, 86, 571, -11, 523, -61, -1045, -877, -262, -244 },
			{ 828, 577, 0, 550, 0, 0, 0, 13, 24, -5, 371, -304, 186, -17, -540, 84, 499, -52, 527, -64, -951, -850, -267, -239 },
			{ 844, 649, 0, 558, 0, 0, 0, -84, 32, -109, 343, -238, 198, -52, -555, 82, 444, -65, 525, -69, -865, -821, -275, -236 },
			{ 858, 715, 0, 565, 0, 0, 0, -168, 42, -216, 305, -187, 205, -83, -511, 80, 405, -58, 516, -76, -783, -788, -280, -234 },
			{ 871, 774, 0, 570, 0, 0, 0, -200, 55, -260, 269, -141, 203, -99, -454, 78, 372, -51, 499, -85, -705, -754, -280, -234 },
			{ 882, 824, 0, 574, 0, 0, 0, -190, 67, -249, 237, -97, 194, -108, -399, 76, 340, -49, 476, -95, -632, -717, -280, -234 },
			{ 891, 861, 0, 577, 0, 0, 0, -166, 78, -217, 187, -56, 171, -108, -335, 74, 297, -43, 446, -93, -549, -672, -284, -236 },
			{ 897, 885, 0, 579, 0, 0, 0, -141, 85, -182, 106, -10, 118, -88, -249, 71, 232, -27, 410, -61, -437, -612, -294, -240 },
			{ 899, 896, 0, 580, 0, 0, 0, -132, 89, -161, 44, 53, 61, -70, -176, 69, 167, -10, 381, -19, -313, -555, -301, -244 },
			{ 900, 899, 0, 580, 0, 0, 0, -137, 90, -155, 13, 126, 29, -72, -120, 66, 111, -1, 354, -2, -199, -505, -308, -248 },
			{ 900, 900, 0, 580, 0, 0, 0, -141, 90, -149, 1, 197, 18, -85, -76, 63, 67, 4, 314, 0, -111, -461, -314, -251 },
			{ 900, 900, 0, 580, 0, 0, 0, -138, 90, -140, -3, 254, 16, -100, -44, 61, 37, 17, 268, 0, -56, -427, -321, -254 },
			{ 900, 900, 0, 580, 0, 0, 0, -131, 90, -131, -9, 296, 16, -112, -21, 59, 20, 34, 224, 0, -25, -399, -322, -259 },
			{ 900, 900, 0, 580, 0, 0, 0, -130, 90, -131, -14, 322, 16, -117, -7, 57, 12, 47, 200, 0, -9, -375, -327, -272 },
			{ 900, 900, 0, 580, 0, 0, 0, -134, 90, -139, -15, 335, 17, -120, -1, 56, 9, 54, 189, 0, -4, -360, -344, -292 },
			{ 900, 900, 0, 580, 0, 0, 0, -142, 90, -155, -16, 342, 17, -123, 3, 56, 8, 57, 179, 0, -2, -341, -351, -313 },
			{ 900, 900, 0, 580, 0, 0, 0, -140, 90, -156, -17, 347, 16, -124, 6, 55, 7, 60, 169, 0, -1, -321, -351, -337 },
		},
		Hips = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, -1, 1 },
			{ 0, -3, 2 },
			{ -1, -5, 2 },
			{ -1, -8, 2 },
			{ -2, -11, 1 },
			{ -2, -16, 0 },
			{ -3, -20, -2 },
			{ -4, -26, -4 },
			{ -6, -33, -7 },
			{ -7, -40, -11 },
			{ -9, -49, -16 },
			{ -11, -58, -23 },
			{ -13, -69, -30 },
			{ -15, -80, -38 },
			{ -18, -91, -48 },
			{ -21, -103, -58 },
			{ -24, -115, -68 },
			{ -27, -127, -78 },
			{ -31, -139, -89 },
			{ -35, -152, -100 },
			{ -39, -165, -111 },
			{ -44, -179, -122 },
			{ -48, -194, -134 },
			{ -53, -211, -146 },
			{ -59, -229, -158 },
			{ -64, -251, -171 },
			{ -71, -276, -184 },
			{ -77, -308, -198 },
			{ -84, -345, -212 },
			{ -91, -386, -225 },
			{ -99, -431, -238 },
			{ -107, -475, -250 },
			{ -116, -516, -260 },
			{ -124, -551, -267 },
			{ -134, -579, -272 },
			{ -143, -601, -274 },
			{ -153, -617, -272 },
			{ -163, -628, -267 },
			{ -173, -636, -259 },
			{ -183, -641, -248 },
			{ -194, -645, -234 },
			{ -204, -647, -219 },
			{ -215, -648, -203 },
			{ -226, -649, -186 },
			{ -237, -649, -170 },
			{ -248, -649, -154 },
			{ -260, -649, -141 },
			{ -273, -649, -129 },
			{ -285, -648, -116 },
			{ -279, -648, -113 },
			{ -273, -648, -110 },
			{ -268, -649, -105 },
			{ -262, -649, -99 },
			{ -255, -650, -91 },
			{ -249, -650, -82 },
			{ -238, -642, -70 },
			{ -216, -620, -55 },
			{ -173, -578, -31 },
			{ -103, -521, 0 },
			{ -9, -454, 27 },
			{ 108, -387, 40 },
			{ 256, -325, 30 },
			{ 443, -276, -11 },
			{ 662, -253, -82 },
			{ 881, -262, -169 },
			{ 1072, -292, -247 },
			{ 1221, -325, -300 },
			{ 1340, -352, -329 },
			{ 1461, -379, -340 },
			{ 1565, -410, -334 },
			{ 1595, -423, -273 },
			{ 1777, -453, -49 },
			{ 2229, -588, 242 },
			{ 2942, -771, 224 },
			{ 3272, -955, 173 },
			{ 3427, -1062, 158 },
			{ 3546, -1141, 141 },
			{ 3649, -1224, 127 },
			{ 3730, -1305, 124 },
			{ 3787, -1375, 133 },
			{ 3822, -1422, 157 },
			{ 3834, -1449, 186 },
			{ 3840, -1467, 206 },
			{ 3849, -1478, 240 },
			{ 3847, -1482, 268 },
			{ 3842, -1480, 288 },
			{ 3841, -1476, 307 },
			{ 3841, -1476, 319 },
			{ 3839, -1478, 326 },
			{ 3838, -1479, 331 },
			{ 3838, -1479, 334 },
		},
		Head = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, -1, 0 },
			{ 0, -3, -1 },
			{ 0, -5, -4 },
			{ 0, -8, -8 },
			{ 0, -11, -14 },
			{ 0, -16, -21 },
			{ 0, -21, -30 },
			{ 0, -26, -39 },
			{ 0, -33, -50 },
			{ 0, -41, -62 },
			{ 0, -50, -75 },
			{ 0, -60, -89 },
			{ 0, -71, -104 },
			{ 0, -82, -119 },
			{ 0, -94, -134 },
			{ 0, -106, -150 },
			{ 0, -118, -167 },
			{ 0, -130, -183 },
			{ 0, -143, -200 },
			{ 0, -156, -217 },
			{ 0, -170, -233 },
			{ 0, -185, -250 },
			{ 0, -200, -266 },
			{ 0, -217, -281 },
			{ 0, -236, -296 },
			{ 0, -258, -311 },
			{ 0, -284, -325 },
			{ 0, -315, -338 },
			{ 0, -352, -350 },
			{ 0, -394, -361 },
			{ 0, -438, -370 },
			{ 0, -482, -379 },
			{ 0, -524, -386 },
			{ 0, -559, -392 },
			{ 0, -588, -396 },
			{ 0, -610, -399 },
			{ 0, -627, -400 },
			{ 0, -639, -400 },
			{ 0, -648, -400 },
			{ 0, -655, -400 },
			{ 0, -660, -400 },
			{ 0, -664, -400 },
			{ 0, -668, -400 },
			{ 0, -671, -400 },
			{ 0, -674, -400 },
			{ 0, -677, -400 },
			{ 0, -679, -400 },
			{ 0, -682, -400 },
			{ 0, -685, -400 },
		},
	},
	Right = {
		Turns = {
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, 0, 1, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -2, 3, 0, 1, -3, 0, 5, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -8, 9, 1, 3, -12, -1, 18, 1 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -19, 22, 2, 8, -30, -3, 46, 2 },
			{ 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, -33, 39, 4, 14, -57, -7, 85, 5 },
			{ 0, 0, 0, 0, -2, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 1, -44, 56, 7, 18, -89, -15, 128, 9 },
			{ 0, 0, 0, 0, -3, 0, 1, 3, 0, 0, 0, 0, 0, 0, 1, 1, -46, 68, 12, 20, -120, -26, 162, 15 },
			{ 0, 0, 0, 0, -5, 0, 1, 5, 0, 0, 0, 0, 1, 0, 2, 2, -39, 73, 19, 20, -148, -41, 184, 22 },
			{ 0, 0, 0, 0, -7, 0, 1, 7, 0, 1, 1, 0, 1, 0, 3, 3, -23, 73, 28, 20, -176, -60, 195, 32 },
			{ 0, -1, 0, 0, -10, 0, 2, 10, 0, 1, 1, -1, 1, 0, 4, 4, -2, 71, 40, 20, -206, -84, 202, 44 },
			{ 0, -1, 0, 0, -13, 0, 2, 13, 0, 1, 1, -1, 2, 0, 5, 5, 24, 69, 54, 20, -239, -111, 209, 57 },
			{ -1, -1, 0, 0, -16, 0, 3, 16, 0, 1, 2, -1, 3, 0, 7, 7, 53, 65, 71, 19, -275, -142, 214, 71 },
			{ -1, -1, 0, 1, -18, 0, 4, 18, 0, 2, 3, -2, 3, 0, 9, 9, 84, 61, 88, 19, -313, -174, 219, 86 },
			{ -1, -2, 0, 1, -21, 0, 4, 21, 0, 2, 3, -2, 4, 0, 11, 11, 117, 56, 107, 19, -353, -209, 225, 102 },
			{ -1, -2, 0, 1, -24, 0, 5, 24, 0, 2, 4, -3, 6, 0, 13, 13, 150, 51, 127, 18, -396, -245, 232, 118 },
			{ -1, -2, 0, 1, -26, 0, 6, 26, 0, 3, 5, -3, 7, 0, 16, 16, 185, 43, 147, 17, -443, -283, 235, 136 },
			{ -2, -2, 0, 1, -29, 0, 7, 29, 0, 3, 6, -4, 9, 0, 20, 20, 220, 32, 166, 14, -493, -322, 232, 155 },
			{ -2, -3, 0, 1, -31, 0, 8, 31, 0, 4, 8, -5, 11, 0, 23, 23, 249, 21, 184, 9, -544, -361, 224, 177 },
			{ -2, -3, 0, 2, -33, 0, 9, 33, 0, 5, 9, -5, 13, 0, 27, 27, 269, 12, 199, 5, -593, -398, 211, 199 },
			{ -2, -4, 0, 2, -35, 0, 10, 35, 0, 5, 11, -6, 14, 0, 30, 30, 279, 6, 212, 2, -638, -434, 195, 219 },
			{ -3, -4, 0, 2, -37, 0, 11, 37, 0, 6, 12, -7, 16, 0, 33, 33, 283, 3, 225, 0, -680, -467, 176, 234 },
			{ -3, -4, 0, 3, -40, 0, 12, 40, 0, 7, 13, -8, 18, 0, 36, 36, 281, 1, 238, -1, -721, -499, 151, 244 },
			{ -4, -5, 0, 3, -42, 0, 14, 42, 0, 8, 15, -8, 20, 0, 39, 39, 277, 0, 252, -1, -762, -533, 122, 250 },
			{ -4, -5, 0, 3, -44, 0, 15, 44, 0, 8, 17, -9, 23, 0, 42, 42, 270, 0, 267, -1, -804, -569, 87, 254 },
			{ -5, -6, 0, 4, -45, 0, 16, 45, 0, 9, 18, -10, 25, 0, 45, 45, 263, 0, 281, -1, -845, -606, 49, 257 },
			{ -5, -6, 0, 4, -47, 0, 18, 47, 0, 10, 21, -11, 28, 0, 49, 49, 254, 0, 295, -1, -884, -643, 10, 260 },
			{ -6, -7, 0, 4, -48, 0, 19, 48, 0, 11, 23, -12, 31, 0, 52, 52, 245, 0, 308, -1, -920, -679, -31, 264 },
			{ -6, -7, 0, 5, -49, 0, 20, 49, 0, 12, 25, -13, 35, 0, 56, 56, 235, 0, 321, -1, -951, -712, -70, 267 },
			{ -7, -8, 0, 5, -49, 0, 22, 49, 0, 14, 28, -15, 38, 0, 60, 60, 225, 0, 332, -1, -976, -741, -106, 270 },
			{ -8, -8, 0, 6, -49, 0, 23, 49, 0, 15, 30, -16, 42, 0, 63, 63, 215, 0, 339, -1, -995, -769, -139, 272 },
			{ -8, -9, 0, 6, -49, 0, 25, 49, 0, 16, 33, -17, 46, 0, 67, 67, 205, 0, 339, 0, -1007, -797, -169, 269 },
			{ -9, -10, 0, 7, -48, 0, 26, 49, 0, 17, 36, -18, 50, 0, 70, 70, 196, 1, 323, 1, -1013, -835, -197, 254 },
			{ -10, -10, 0, 7, -47, 0, 27, 48, 0, 19, 39, -20, 55, 0, 74, 74, 187, 3, 286, 2, -1014, -888, -222, 213 },
			{ -11, -11, 0, 8, -46, 0, 29, 47, 0, 20, 42, -21, 59, 0, 77, 77, 178, 4, 239, 4, -1012, -945, -245, 140 },
			{ -11, -11, 0, 8, -45, 0, 30, 46, 0, 22, 46, -23, 64, 0, 80, 80, 167, 5, 201, 4, -1010, -989, -266, 45 },
			{ -12, -12, 0, 9, -43, 0, 32, 45, 0, 23, 49, -24, 69, 0, 84, 84, 155, 4, 182, 4, -1009, -1010, -285, -50 },
			{ -13, -13, 0, 10, -42, 0, 33, 44, 0, 25, 53, -26, 75, 0, 87, 87, 143, 3, 174, 3, -1008, -1018, -302, -132 },
			{ -14, -13, 0, 10, -41, 0, 35, 43, 0, 27, 57, -27, 80, 0, 89, 89, 133, 2, 168, 2, -1007, -1021, -317, -196 },
			{ -16, -14, 0, 11, -41, 0, 36, 41, 0, 28, 61, -29, 86, 0, 92, 92, 124, 1, 163, 1, -1006, -1025, -329, -244 },
			{ -17, -14, 0, 12, -41, 0, 38, 40, 0, 30, 65, -30, 92, 0, 95, 95, 117, 1, 157, 1, -1005, -1029, -338, -280 },
			{ -18, -15, 0, 12, -41, 0, 39, 39, 0, 32, 70, -32, 98, 0, 97, 97, 112, 1, 152, 1, -1004, -1033, -345, -306 },
			{ -19, -16, 0, 13, -42, 0, 40, 38, 0, 34, 74, -34, 105, 0, 99, 99, 108, 0, 149, 0, -1004, -1037, -350, -323 },
			{ -20, -16, 0, 14, -44, 0, 42, 37, 0, 36, 79, -36, 112, 0, 101, 101, 106, 0, 146, 0, -1004, -1041, -353, -335 },
			{ -22, -17, 0, 15, -46, 0, 43, 36, 0, 38, 84, -37, 119, 0, 103, 103, 105, 0, 145, 0, -1006, -1044, -355, -343 },
			{ -23, -17, 0, 16, -48, 0, 44, 34, 0, 40, 89, -39, 127, 0, 105, 105, 105, 0, 145, 0, -1008, -1047, -357, -349 },
			{ -25, -18, 0, 16, -51, 0, 46, 33, 0, 43, 94, -41, 134, 0, 106, 106, 105, 0, 145, 0, -1010, -1049, -358, -353 },
			{ -26, -19, 0, 17, -54, 0, 47, 31, 0, 45, 100, -43, 142, 0, 108, 108, 106, 0, 146, 0, -1013, -1051, -359, -355 },
			{ -28, -19, 0, 18, -57, 0, 48, 30, 0, 47, 105, -45, 151, 0, 109, 110, 107, 0, 147, 0, -1016, -1053, -359, -357 },
			{ -29, -20, 0, 19, -60, 0, 49, 28, 0, 50, 111, -47, 159, 0, 111, 111, 109, 0, 149, 0, -1019, -1055, -359, -358 },
			{ -31, -20, 0, 20, -63, 0, 50, 25, 0, 52, 117, -49, 168, 0, 113, 113, 111, 0, 151, 0, -1021, -1056, -360, -358 },
			{ -33, -21, 0, 21, -67, 0, 51, 22, 0, 54, 122, -51, 176, 0, 114, 114, 113, 0, 153, 0, -1023, -1057, -360, -359 },
			{ -34, -21, 0, 22, -70, 0, 53, 18, 0, 57, 130, -53, 187, 0, 116, 116, 115, 0, 155, 0, -1026, -1058, -360, -359 },
			{ -36, -22, 0, 23, -74, 0, 54, 17, 0, 58, 131, -53, 188, 0, 117, 117, 116, 0, 156, 0, -1026, -1058, -360, -359 },
			{ -38, -22, 0, 25, -79, 0, 54, 15, 0, 58, 132, -54, 190, 0, 117, 117, 117, 0, 157, 0, -1026, -1058, -360, -359 },
			{ -40, -23, 0, 26, -84, 0, 55, 12, 0, 58, 134, -54, 193, 0, 118, 118, 118, 0, 158, 0, -1026, -1058, -359, -359 },
			{ -42, -24, 0, 27, -89, 0, 56, 8, 0, 59, 136, -55, 196, 0, 118, 118, 119, 0, 160, 0, -1026, -1057, -359, -359 },
			{ -44, -24, 0, 28, -93, 0, 57, 3, 0, 60, 138, -56, 199, 0, 119, 119, 121, 0, 162, 0, -1026, -1057, -359, -358 },
			{ -47, -25, 0, 29, -97, 0, 57, -3, 0, 60, 141, -57, 203, 0, 121, 120, 124, 0, 165, 0, -1026, -1056, -358, -358 },
			{ -51, -25, 0, 31, -99, 0, 58, -10, 0, 61, 144, -57, 207, 0, 122, 121, 127, 0, 169, 0, -1025, -1054, -357, -357 },
			{ -59, -25, 0, 32, -100, 0, 59, -17, 0, 63, 147, -58, 212, 0, 123, 122, 130, 0, 173, 0, -1024, -1052, -356, -356 },
			{ -75, -26, 0, 33, -100, 0, 59, -23, 0, 64, 151, -59, 217, 0, 125, 124, 134, 0, 177, 0, -1023, -1050, -355, -354 },
			{ -101, -26, 0, 35, -100, 0, 59, -29, 0, 67, 154, -60, 223, 0, 127, 125, 138, 0, 182, 0, -1022, -1048, -353, -353 },
			{ -134, -27, 0, 36, -99, 0, 60, -35, 0, 70, 158, -62, 229, 0, 129, 126, 143, 0, 188, 0, -1021, -1044, -351, -351 },
			{ -175, -27, 0, 38, -99, 0, 60, -40, 0, 74, 163, -63, 235, 0, 131, 128, 148, 0, 194, 0, -1019, -1041, -349, -349 },
			{ -221, -27, 0, 40, -98, 0, 60, -45, 0, 78, 167, -64, 242, 0, 134, 130, 154, 0, 200, 0, -1017, -1037, -347, -346 },
			{ -275, -28, 0, 43, -98, 0, 60, -50, 0, 82, 172, -66, 249, 0, 137, 132, 159, 0, 207, 0, -1015, -1033, -344, -344 },
			{ -342, -28, 0, 50, -97, 0, 60, -55, 0, 85, 178, -67, 257, 0, 139, 134, 165, 0, 213, 0, -1013, -1028, -341, -341 },
			{ -420, -28, 0, 58, -96, 0, 60, -59, 0, 88, 183, -68, 266, 1, 143, 136, 172, 0, 220, -1, -1010, -1022, -338, -338 },
			{ -507, -29, 0, 69, -96, 0, 60, -63, 0, 90, 189, -70, 279, 14, 146, 141, 178, 0, 228, -10, -1008, -1012, -334, -335 },
			{ -603, -29, 0, 79, -95, 0, 60, -60, 0, 95, 196, -72, 310, 69, 149, 155, 185, 0, 239, -41, -1005, -990, -331, -332 },
			{ -703, -29, 0, 88, -94, 0, 60, 21, 0, 129, 205, -73, 455, 265, 153, 225, 192, 0, 242, -49, -1001, -968, -327, -330 },
			{ -790, -29, 0, 95, -93, 0, 60, 231, 0, 202, 216, -75, 738, 626, 156, 318, 200, 0, 232, 2, -998, -967, -323, -327 },
			{ -847, -30, 0, 98, -92, 0, 59, 407, 0, 238, 228, -77, 854, 816, 160, 313, 207, 0, 232, 11, -994, -964, -318, -321 },
			{ -875, -30, 0, 100, -91, 0, 57, 537, 0, 241, 240, -80, 851, 862, 164, 523, 215, 0, 240, 3, -990, -958, -314, -315 },
			{ -887, -30, 0, 100, -90, 0, 54, 641, 0, 242, 252, -82, 844, 871, 168, 843, 223, 0, 248, 2, -986, -951, -309, -310 },
			{ -893, -30, 0, 100, -89, 0, 49, 655, 0, 256, 264, -85, 842, 871, 172, 968, 231, 0, 257, 2, -981, -944, -304, -305 },
			{ -897, -30, 0, 100, -88, 0, 45, 652, 0, 278, 275, -88, 842, 870, 177, 967, 239, 0, 265, 2, -977, -936, -299, -300 },
			{ -899, -30, 0, 100, -87, 0, 41, 627, 0, 280, 286, -91, 843, 870, 181, 980, 247, 0, 273, 2, -972, -928, -293, -295 },
			{ -900, -29, 0, 100, -87, 0, 39, 659, 0, 303, 297, -94, 845, 871, 185, 939, 255, 0, 281, 2, -966, -920, -288, -289 },
			{ -900, -28, 0, 100, -86, 0, 38, 712, 0, 307, 308, -98, 847, 872, 190, 914, 264, 0, 288, 2, -961, -911, -283, -284 },
			{ -900, -26, 0, 100, -85, 0, 36, 696, 0, 267, 318, -102, 847, 874, 194, 922, 272, 0, 294, 2, -955, -902, -277, -278 },
			{ -900, -23, 0, 100, -84, 0, 35, 641, 0, 234, 328, -106, 848, 876, 198, 944, 281, 0, 300, 2, -948, -892, -272, -273 },
			{ -900, -20, 0, 100, -83, 0, 34, 624, 0, 163, 338, -111, 848, 879, 203, 970, 291, 0, 306, 2, -939, -880, -265, -266 },
			{ -900, -17, 0, 100, -83, 0, 33, 645, 0, 42, 362, -122, 849, 882, 215, 950, 314, 0, 319, 1, -918, -851, -251, -252 },
			{ -900, -14, 0, 100, -82, 0, 32, 528, 0, 94, 401, -142, 849, 884, 234, 870, 353, 0, 339, 1, -880, -800, -226, -227 },
			{ -900, -10, 0, 100, -81, 0, 32, 442, 0, 170, 421, -153, 850, 889, 244, 862, 374, 0, 349, 1, -859, -772, -213, -214 },
			{ -900, -7, 0, 100, -81, 0, 31, 430, 0, 206, 431, -159, 851, 892, 250, 870, 386, 0, 354, 1, -846, -756, -206, -206 },
			{ -900, -5, 0, 100, -81, 0, 31, 464, 0, 230, 444, -167, 862, 895, 257, 806, 401, 0, 358, 1, -827, -733, -197, -197 },
			{ -900, -2, 0, 100, -80, 0, 30, 522, 0, 196, 452, -172, 875, 902, 261, 805, 411, 0, 361, 1, -816, -719, -191, -192 },
			{ -900, -1, 0, 100, -80, 0, 30, 496, 0, 105, 456, -175, 861, 951, 263, 870, 416, 0, 362, 1, -810, -711, -188, -189 },
			{ -900, 0, 0, 100, -80, 0, 30, 426, 0, -6, 460, -177, 856, 1016, 265, 949, 421, 0, 363, 0, -804, -704, -186, -186 },
			{ -900, 0, 0, 100, -80, 0, 30, 504, 0, 89, 466, -182, 868, 953, 269, 922, 429, 0, 365, 0, -792, -690, -181, -181 },
			{ -900, 0, 0, 100, -80, 0, 30, 572, 0, 187, 477, -190, 871, 905, 275, 881, 443, 0, 368, 0, -774, -668, -173, -173 },
			{ -900, 0, 0, 100, -80, 0, 30, 656, 0, 207, 482, -193, 877, 900, 278, 900, 450, 0, 370, 0, -765, -658, -169, -169 },
		},
		Hips = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 1, 0 },
			{ 0, 1, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 1 },
			{ 1, -1, 2 },
			{ 1, -3, 2 },
			{ 2, -5, 2 },
			{ 4, -9, 1 },
			{ 6, -13, 0 },
			{ 8, -17, -2 },
			{ 11, -23, -4 },
			{ 14, -30, -7 },
			{ 17, -37, -11 },
			{ 21, -46, -17 },
			{ 25, -56, -23 },
			{ 29, -67, -30 },
			{ 34, -78, -39 },
			{ 39, -91, -49 },
			{ 45, -103, -59 },
			{ 51, -116, -69 },
			{ 57, -129, -80 },
			{ 63, -142, -91 },
			{ 70, -156, -102 },
			{ 77, -169, -113 },
			{ 85, -183, -124 },
			{ 93, -197, -137 },
			{ 101, -212, -149 },
			{ 109, -229, -162 },
			{ 118, -248, -176 },
			{ 127, -271, -190 },
			{ 136, -299, -204 },
			{ 146, -334, -219 },
			{ 156, -375, -233 },
			{ 166, -420, -247 },
			{ 176, -467, -260 },
			{ 187, -513, -271 },
			{ 198, -554, -280 },
			{ 209, -589, -287 },
			{ 220, -616, -291 },
			{ 232, -637, -292 },
			{ 243, -652, -291 },
			{ 255, -663, -287 },
			{ 267, -670, -282 },
			{ 280, -675, -275 },
			{ 292, -679, -266 },
			{ 305, -681, -256 },
			{ 318, -682, -246 },
			{ 331, -683, -234 },
			{ 344, -683, -222 },
			{ 357, -683, -209 },
			{ 370, -683, -196 },
			{ 384, -682, -183 },
			{ 379, -680, -182 },
			{ 375, -676, -181 },
			{ 370, -671, -178 },
			{ 365, -665, -174 },
			{ 359, -657, -169 },
			{ 353, -646, -162 },
			{ 342, -632, -154 },
			{ 321, -609, -143 },
			{ 279, -574, -129 },
			{ 210, -526, -112 },
			{ 116, -471, -91 },
			{ -1, -413, -66 },
			{ -141, -358, -39 },
			{ -313, -312, -7 },
			{ -530, -281, 32 },
			{ -788, -277, 82 },
			{ -1064, -299, 151 },
			{ -1341, -337, 247 },
			{ -1643, -388, 340 },
			{ -2070, -500, 1120 },
			{ -2264, -672, 1340 },
			{ -2312, -742, 1367 },
			{ -2326, -746, 1372 },
			{ -2329, -740, 1372 },
			{ -2327, -738, 1371 },
			{ -2323, -739, 1369 },
			{ -2321, -742, 1366 },
			{ -2321, -744, 1359 },
			{ -2318, -746, 1352 },
			{ -2315, -747, 1345 },
			{ -2313, -748, 1338 },
			{ -2312, -748, 1330 },
			{ -2311, -747, 1322 },
			{ -2310, -748, 1314 },
			{ -2310, -747, 1308 },
			{ -2313, -740, 1302 },
			{ -2317, -735, 1299 },
			{ -2311, -741, 1310 },
			{ -2308, -745, 1329 },
			{ -2313, -739, 1309 },
			{ -2316, -733, 1294 },
			{ -2318, -729, 1292 },
		},
		Head = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 1, 0 },
			{ 0, 1, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, -1, -1 },
			{ 0, -3, -4 },
			{ 0, -5, -8 },
			{ 0, -9, -14 },
			{ 0, -13, -21 },
			{ 0, -18, -30 },
			{ 0, -24, -39 },
			{ 0, -30, -50 },
			{ 0, -38, -62 },
			{ 0, -47, -75 },
			{ 0, -57, -89 },
			{ 0, -68, -104 },
			{ 0, -80, -119 },
			{ 0, -93, -134 },
			{ 0, -106, -150 },
			{ 0, -120, -167 },
			{ 0, -133, -183 },
			{ 0, -147, -200 },
			{ 0, -160, -217 },
			{ 0, -174, -233 },
			{ 0, -189, -250 },
			{ 0, -204, -266 },
			{ 0, -219, -281 },
			{ 0, -237, -296 },
			{ 0, -256, -311 },
			{ 0, -280, -325 },
			{ 0, -308, -338 },
			{ 0, -343, -350 },
			{ 0, -384, -361 },
			{ 0, -430, -370 },
			{ 0, -477, -379 },
			{ 0, -523, -386 },
			{ 0, -565, -392 },
			{ 0, -601, -396 },
			{ 0, -629, -399 },
			{ 0, -651, -400 },
			{ 0, -668, -400 },
			{ 0, -681, -400 },
			{ 0, -691, -400 },
			{ 0, -699, -400 },
			{ 0, -705, -400 },
			{ 0, -711, -400 },
			{ 0, -716, -400 },
			{ 0, -721, -400 },
			{ 0, -726, -400 },
			{ 0, -731, -400 },
			{ 0, -736, -400 },
			{ 0, -742, -400 },
		},
	},
	Left = {
		Turns = {
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, 0, 1 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, -2, -3, 0, -3, 0, 5 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, -3, -8, -9, -1, -12, 1, 19 },
			{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, -8, -19, -22, -3, -31, 2, 48 },
			{ 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 4, -13, -35, -40, -7, -59, 5, 91 },
			{ 0, 0, 0, 0, -2, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 1, 7, -17, -47, -57, -15, -92, 8, 136 },
			{ 0, 0, 0, 0, -3, 0, -1, 3, 1, 0, 0, 0, 0, 0, 1, 1, 12, -18, -50, -68, -25, -123, 14, 170 },
			{ 0, 0, 0, 0, -5, 0, -1, 5, 1, -1, 1, 0, 1, 0, 2, 2, 19, -19, -43, -72, -40, -151, 22, 190 },
			{ 0, 0, 0, 0, -7, 0, -2, 7, 2, -1, 1, 0, 1, 0, 3, 3, 28, -19, -26, -73, -60, -178, 31, 201 },
			{ 0, 0, 0, 0, -10, 0, -2, 10, 2, -1, 2, 0, 1, 0, 4, 4, 40, -20, -3, -71, -84, -207, 43, 207 },
			{ 0, 0, 0, 1, -13, 0, -3, 13, 3, -2, 2, 0, 2, 0, 5, 5, 55, -20, 23, -69, -112, -240, 57, 213 },
			{ 0, 1, 0, 1, -16, 0, -4, 16, 4, -2, 3, 0, 2, 0, 7, 7, 71, -20, 52, -66, -142, -275, 71, 218 },
			{ 1, 1, 0, 1, -18, 0, -5, 18, 5, -3, 4, 0, 3, 0, 9, 9, 89, -20, 81, -62, -176, -313, 87, 223 },
			{ 1, 1, 0, 1, -21, 1, -6, 21, 6, -3, 5, 0, 4, 0, 11, 11, 108, -19, 111, -60, -211, -352, 103, 229 },
			{ 1, 1, 0, 1, -24, 1, -7, 24, 7, -4, 7, 0, 5, 0, 13, 13, 127, -18, 141, -56, -247, -393, 120, 236 },
			{ 1, 1, 0, 2, -26, 1, -8, 26, 8, -5, 8, 0, 6, 0, 16, 16, 147, -16, 172, -50, -284, -437, 137, 241 },
			{ 1, 2, 0, 2, -29, 1, -10, 29, 9, -5, 10, 0, 7, 0, 19, 19, 165, -10, 204, -38, -321, -484, 156, 239 },
			{ 2, 2, 0, 2, -31, 1, -11, 31, 11, -6, 13, 0, 8, 0, 23, 23, 182, -3, 234, -24, -359, -535, 177, 230 },
			{ 2, 2, 0, 2, -33, 1, -12, 33, 12, -7, 15, 0, 10, 0, 26, 26, 197, 5, 258, -10, -397, -586, 199, 216 },
			{ 2, 3, 0, 3, -35, 2, -14, 35, 14, -8, 18, 0, 11, 0, 29, 29, 212, 10, 272, 0, -432, -633, 218, 198 },
			{ 2, 3, 0, 3, -37, 2, -15, 37, 16, -9, 20, 0, 13, 0, 33, 33, 225, 14, 278, 7, -466, -677, 233, 177 },
			{ 3, 3, 0, 3, -40, 2, -17, 40, 17, -10, 22, 0, 14, 0, 36, 36, 239, 17, 278, 11, -499, -718, 243, 151 },
			{ 3, 4, 0, 4, -42, 2, -19, 42, 19, -11, 25, 0, 16, 0, 39, 39, 253, 20, 275, 14, -533, -760, 249, 121 },
			{ 4, 4, 0, 4, -44, 3, -20, 44, 21, -13, 28, 0, 17, 0, 42, 42, 268, 22, 269, 16, -569, -802, 253, 87 },
			{ 4, 5, 0, 5, -45, 3, -22, 45, 23, -14, 31, 0, 19, 0, 45, 45, 282, 25, 262, 18, -606, -844, 257, 49 },
			{ 4, 5, 0, 5, -47, 3, -24, 47, 25, -15, 34, 0, 21, 0, 49, 49, 295, 27, 253, 20, -643, -884, 260, 9 },
			{ 5, 6, 0, 6, -48, 4, -26, 48, 27, -17, 38, 0, 23, 0, 52, 52, 309, 30, 244, 23, -679, -920, 264, -31 },
			{ 5, 6, 0, 6, -49, 4, -28, 49, 29, -18, 42, 0, 25, 0, 56, 56, 321, 33, 235, 25, -712, -951, 267, -70 },
			{ 6, 7, 0, 7, -49, 5, -30, 49, 31, -20, 46, 0, 27, 0, 60, 60, 332, 35, 225, 27, -742, -976, 270, -106 },
			{ 7, 7, 0, 8, -49, 5, -31, 49, 33, -22, 51, 0, 30, 0, 63, 63, 340, 38, 215, 29, -769, -994, 271, -139 },
			{ 7, 8, 0, 8, -49, 6, -33, 49, 36, -23, 55, 0, 32, 0, 67, 67, 342, 39, 205, 33, -797, -1005, 267, -169 },
			{ 8, 9, 0, 9, -48, 6, -35, 49, 38, -25, 60, 0, 35, 0, 70, 70, 332, 37, 196, 41, -834, -1007, 246, -197 },
			{ 9, 10, 0, 10, -47, 7, -37, 48, 40, -27, 66, 0, 37, 0, 74, 74, 305, 29, 188, 52, -885, -999, 195, -222 },
			{ 9, 10, 0, 10, -46, 7, -39, 47, 43, -29, 71, 0, 40, 0, 77, 77, 267, 22, 180, 63, -941, -989, 112, -246 },
			{ 10, 11, 0, 11, -45, 8, -41, 46, 45, -31, 77, 0, 43, 0, 80, 80, 232, 21, 169, 68, -985, -984, 14, -267 },
			{ 11, 12, 0, 12, -43, 8, -43, 45, 48, -33, 83, 0, 46, 0, 84, 84, 208, 27, 157, 67, -1007, -986, -78, -286 },
			{ 12, 13, 0, 13, -42, 9, -45, 44, 50, -36, 89, 0, 49, 0, 87, 87, 193, 37, 145, 63, -1016, -991, -153, -303 },
			{ 13, 14, 0, 14, -41, 10, -47, 43, 53, -38, 96, 0, 52, 0, 89, 89, 182, 46, 134, 60, -1020, -996, -211, -317 },
			{ 14, 15, 0, 15, -41, 11, -49, 41, 55, -40, 102, 0, 55, 0, 92, 92, 171, 53, 124, 59, -1024, -998, -254, -329 },
			{ 14, 16, 0, 15, -41, 11, -51, 40, 58, -43, 110, 0, 58, 0, 95, 95, 162, 60, 118, 58, -1028, -1000, -287, -338 },
			{ 16, 17, 0, 16, -42, 12, -53, 39, 61, -45, 117, 0, 62, 0, 97, 97, 154, 65, 114, 59, -1030, -1003, -310, -345 },
			{ 17, 18, 0, 17, -43, 13, -55, 38, 63, -48, 125, 0, 65, 0, 99, 99, 145, 70, 115, 60, -1030, -1008, -326, -350 },
			{ 18, 19, 0, 18, -46, 14, -57, 37, 66, -50, 133, 0, 68, 0, 101, 101, 136, 74, 119, 62, -1027, -1016, -337, -353 },
			{ 19, 21, 0, 19, -48, 15, -58, 36, 69, -53, 141, 0, 72, 0, 103, 103, 127, 78, 125, 64, -1023, -1025, -345, -355 },
			{ 20, 22, 0, 21, -52, 16, -60, 34, 71, -56, 150, 0, 76, 0, 105, 105, 120, 81, 131, 67, -1020, -1034, -350, -357 },
			{ 21, 23, 0, 22, -55, 17, -62, 33, 74, -59, 159, 0, 79, 0, 106, 107, 116, 85, 136, 69, -1018, -1040, -353, -358 },
			{ 23, 25, 0, 23, -58, 18, -63, 31, 77, -62, 168, 0, 83, 0, 108, 108, 113, 89, 140, 71, -1018, -1045, -355, -359 },
			{ 24, 26, 0, 24, -62, 19, -65, 30, 79, -65, 177, 0, 87, 0, 109, 110, 112, 92, 143, 74, -1020, -1049, -357, -359 },
			{ 25, 28, 0, 25, -64, 20, -67, 28, 82, -68, 187, 0, 91, 0, 111, 112, 112, 95, 146, 77, -1021, -1052, -358, -359 },
			{ 27, 29, 0, 27, -66, 21, -68, 25, 85, -71, 197, 0, 95, 0, 113, 113, 113, 99, 149, 79, -1023, -1054, -359, -360 },
			{ 28, 31, 0, 28, -67, 22, -69, 22, 87, -74, 206, 0, 99, 0, 114, 115, 114, 102, 151, 82, -1025, -1056, -359, -360 },
			{ 30, 32, 0, 29, -69, 23, -71, 18, 90, -78, 219, 0, 104, 0, 116, 117, 116, 106, 155, 85, -1027, -1058, -359, -360 },
			{ 31, 34, 0, 31, -65, 25, -72, 17, 93, -78, 220, 0, 104, 0, 117, 117, 117, 106, 155, 85, -1027, -1058, -359, -360 },
			{ 33, 36, 0, 32, -60, 26, -73, 16, 95, -78, 223, 0, 105, 0, 117, 117, 117, 107, 156, 86, -1027, -1058, -359, -360 },
			{ 35, 37, 0, 34, -52, 27, -74, 13, 98, -79, 226, 0, 106, 0, 118, 118, 118, 108, 158, 86, -1027, -1058, -359, -360 },
			{ 36, 39, 0, 35, -44, 29, -75, 10, 101, -80, 229, 0, 108, 0, 118, 118, 119, 109, 160, 87, -1027, -1057, -359, -359 },
			{ 39, 41, 0, 37, -37, 30, -76, 6, 103, -81, 233, 0, 109, 0, 119, 119, 121, 110, 163, 88, -1026, -1057, -359, -359 },
			{ 43, 43, 0, 38, -31, 32, -77, 2, 106, -82, 237, 0, 111, 0, 120, 120, 123, 111, 166, 89, -1026, -1056, -358, -359 },
			{ 51, 45, 0, 40, -27, 33, -78, -2, 109, -83, 242, 0, 112, 0, 122, 120, 125, 112, 171, 90, -1025, -1056, -358, -358 },
			{ 65, 47, 0, 42, -23, 35, -79, -6, 111, -85, 248, 0, 114, 0, 123, 121, 128, 114, 176, 91, -1024, -1055, -357, -357 },
			{ 85, 49, 0, 43, -20, 36, -79, -10, 114, -88, 253, 0, 116, 0, 125, 122, 131, 115, 181, 92, -1023, -1053, -356, -356 },
			{ 111, 52, 0, 45, -16, 38, -79, -14, 116, -91, 260, 0, 119, 0, 127, 123, 134, 117, 187, 93, -1021, -1052, -355, -355 },
			{ 141, 54, 0, 47, -13, 40, -80, -17, 118, -95, 267, 0, 121, 0, 129, 124, 138, 118, 194, 95, -1019, -1050, -354, -354 },
			{ 176, 56, 0, 49, -10, 42, -80, -20, 121, -99, 274, 0, 124, 0, 131, 126, 141, 120, 201, 96, -1017, -1048, -352, -353 },
			{ 217, 59, 0, 52, -7, 43, -80, -22, 123, -103, 282, 0, 126, 0, 133, 127, 146, 122, 208, 97, -1015, -1046, -351, -351 },
			{ 269, 61, 0, 58, -4, 45, -80, -25, 126, -106, 290, 0, 129, 0, 136, 128, 150, 124, 216, 99, -1012, -1043, -349, -349 },
			{ 332, 64, 0, 66, -1, 47, -80, -27, 128, -109, 299, 0, 132, 0, 139, 130, 155, 125, 224, 100, -1009, -1040, -347, -347 },
			{ 405, 66, 0, 77, 2, 49, -80, -29, 130, -111, 308, 0, 135, 0, 142, 131, 160, 127, 232, 102, -1006, -1037, -345, -345 },
			{ 489, 69, 0, 88, 5, 51, -80, -30, 132, -113, 319, 0, 139, 0, 145, 133, 166, 129, 240, 103, -1002, -1034, -342, -343 },
			{ 585, 71, 0, 99, 8, 53, -80, -29, 134, -117, 340, -16, 142, 0, 146, 134, 170, 127, 248, 104, -1000, -1030, -340, -340 },
			{ 688, 74, 0, 109, 10, 56, -80, 1, 136, -133, 458, -178, 146, 0, 134, 136, 155, 83, 257, 94, -1018, -1026, -337, -337 },
			{ 778, 78, 0, 115, 13, 59, -80, 67, 138, -143, 774, -546, 151, 0, 144, 137, 113, 3, 268, 70, -1075, -1022, -337, -334 },
			{ 838, 83, 0, 119, 15, 67, -78, 128, 140, -88, 1044, -733, 155, 0, 260, 139, 89, 14, 277, 62, -1130, -1017, -340, -331 },
			{ 867, 93, 0, 120, 18, 85, -73, 215, 142, -34, 1016, -726, 159, 0, 370, 141, 92, 48, 286, 65, -1157, -1013, -343, -328 },
			{ 880, 110, 0, 120, 20, 116, -64, 265, 144, -23, 933, -677, 163, -1, 413, 143, 113, 52, 294, 69, -1204, -1008, -354, -325 },
			{ 889, 133, 0, 120, 22, 156, -52, 264, 145, -29, 914, -629, 166, -2, 416, 145, 159, 51, 302, 73, -1297, -1002, -375, -321 },
			{ 894, 160, 0, 120, 24, 197, -39, 250, 147, -36, 918, -591, 169, -3, 408, 146, 240, 59, 310, 77, -1413, -997, -394, -318 },
			{ 898, 190, 0, 120, 26, 231, -29, 235, 148, -42, 926, -558, 171, -6, 401, 148, 347, 81, 317, 81, -1525, -991, -400, -314 },
			{ 899, 223, 0, 120, 28, 253, -22, 222, 150, -47, 935, -527, 172, -9, 393, 150, 442, 122, 325, 84, -1611, -986, -398, -310 },
			{ 900, 259, 0, 120, 29, 267, -18, 209, 151, -51, 947, -496, 173, -12, 387, 152, 495, 166, 332, 88, -1655, -980, -393, -307 },
			{ 900, 301, 0, 120, 31, 275, -15, 198, 153, -54, 960, -467, 172, -17, 381, 154, 522, 208, 338, 91, -1673, -973, -390, -303 },
			{ 900, 347, 0, 120, 32, 282, -12, 192, 154, -56, 975, -438, 171, -23, 375, 156, 538, 248, 344, 94, -1685, -967, -386, -299 },
			{ 900, 396, 0, 120, 34, 288, -10, 197, 155, -57, 992, -410, 169, -29, 370, 158, 550, 288, 349, 97, -1699, -959, -384, -295 },
			{ 900, 443, 0, 120, 35, 292, -8, 203, 156, -59, 1009, -383, 167, -36, 366, 159, 560, 326, 353, 100, -1717, -952, -381, -291 },
			{ 900, 486, 0, 120, 36, 296, -7, 197, 157, -60, 1028, -356, 164, -44, 361, 161, 568, 361, 357, 103, -1736, -944, -379, -287 },
			{ 900, 522, 0, 120, 37, 298, -5, 183, 157, -59, 1048, -330, 160, -53, 358, 163, 574, 390, 360, 106, -1754, -935, -377, -283 },
			{ 900, 550, 0, 120, 38, 299, -4, 161, 158, -58, 1071, -303, 157, -63, 354, 165, 578, 414, 363, 109, -1769, -927, -374, -279 },
			{ 900, 571, 0, 120, 38, 297, -2, 138, 159, -57, 1096, -276, 154, -79, 351, 167, 585, 435, 365, 111, -1780, -918, -370, -275 },
			{ 900, 587, 0, 120, 39, 294, -2, 120, 159, -57, 1124, -249, 153, -96, 348, 168, 596, 456, 366, 114, -1785, -909, -366, -272 },
			{ 900, 601, 0, 120, 39, 289, -1, 105, 160, -55, 1153, -222, 152, -114, 346, 170, 610, 477, 367, 116, -1786, -900, -362, -268 },
			{ 900, 611, 0, 120, 40, 285, 0, 95, 160, -54, 1181, -196, 151, -130, 343, 171, 622, 495, 368, 118, -1784, -891, -357, -265 },
			{ 900, 617, 0, 120, 40, 282, 0, 88, 160, -51, 1208, -172, 151, -146, 341, 173, 633, 509, 369, 121, -1781, -882, -353, -261 },
			{ 900, 619, 0, 120, 40, 280, 0, 83, 160, -49, 1233, -150, 151, -160, 339, 174, 642, 520, 369, 123, -1774, -874, -348, -258 },
			{ 900, 620, 0, 120, 40, 280, 0, 80, 160, -47, 1251, -134, 150, -170, 338, 175, 650, 528, 370, 124, -1767, -868, -345, -256 },
		},
		Hips = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 1, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, -1, 1 },
			{ -1, -2, 2 },
			{ -2, -4, 2 },
			{ -3, -7, 2 },
			{ -5, -10, 1 },
			{ -7, -14, 0 },
			{ -10, -19, -2 },
			{ -13, -24, -4 },
			{ -17, -30, -7 },
			{ -21, -37, -11 },
			{ -26, -45, -17 },
			{ -31, -54, -23 },
			{ -36, -64, -30 },
			{ -42, -74, -39 },
			{ -49, -85, -48 },
			{ -55, -96, -58 },
			{ -62, -108, -68 },
			{ -69, -119, -79 },
			{ -77, -131, -89 },
			{ -85, -143, -100 },
			{ -93, -155, -111 },
			{ -102, -167, -122 },
			{ -111, -179, -134 },
			{ -120, -193, -146 },
			{ -129, -207, -158 },
			{ -139, -224, -171 },
			{ -148, -244, -184 },
			{ -158, -268, -198 },
			{ -169, -299, -211 },
			{ -179, -335, -225 },
			{ -190, -376, -237 },
			{ -201, -420, -248 },
			{ -212, -462, -258 },
			{ -223, -501, -266 },
			{ -234, -534, -271 },
			{ -246, -561, -273 },
			{ -257, -581, -271 },
			{ -268, -595, -265 },
			{ -279, -605, -257 },
			{ -290, -612, -247 },
			{ -301, -617, -234 },
			{ -311, -619, -219 },
			{ -321, -621, -204 },
			{ -331, -622, -188 },
			{ -341, -622, -173 },
			{ -351, -623, -159 },
			{ -361, -622, -147 },
			{ -370, -622, -139 },
			{ -380, -622, -126 },
			{ -377, -622, -124 },
			{ -375, -621, -121 },
			{ -372, -621, -117 },
			{ -370, -621, -113 },
			{ -367, -620, -107 },
			{ -361, -617, -101 },
			{ -344, -609, -94 },
			{ -313, -599, -87 },
			{ -266, -587, -80 },
			{ -205, -571, -73 },
			{ -132, -538, -65 },
			{ -44, -479, -54 },
			{ 66, -410, -42 },
			{ 210, -338, -31 },
			{ 394, -271, -24 },
			{ 617, -223, -25 },
			{ 878, -209, -38 },
			{ 1183, -260, -74 },
			{ 1497, -396, -177 },
			{ 2031, -554, 329 },
			{ 2000, -657, 298 },
			{ 2046, -682, 351 },
			{ 2029, -723, 433 },
			{ 1969, -754, 556 },
			{ 1911, -778, 727 },
			{ 1874, -810, 892 },
			{ 1844, -844, 1016 },
			{ 1831, -869, 1104 },
			{ 1832, -884, 1183 },
			{ 1837, -898, 1263 },
			{ 1840, -915, 1340 },
			{ 1838, -939, 1413 },
			{ 1831, -967, 1478 },
			{ 1822, -995, 1532 },
			{ 1810, -1021, 1573 },
			{ 1802, -1042, 1599 },
			{ 1802, -1059, 1616 },
			{ 1807, -1073, 1625 },
			{ 1814, -1084, 1630 },
			{ 1822, -1091, 1631 },
			{ 1833, -1095, 1629 },
			{ 1843, -1096, 1625 },
		},
		Head = {
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, 1, 0 },
			{ 0, 0, 0 },
			{ 0, 0, 0 },
			{ 0, -1, 0 },
			{ 0, -2, -1 },
			{ 0, -4, -4 },
			{ 0, -7, -8 },
			{ 0, -10, -14 },
			{ 0, -15, -21 },
			{ 0, -19, -30 },
			{ 0, -25, -39 },
			{ 0, -31, -50 },
			{ 0, -38, -62 },
			{ 0, -46, -75 },
			{ 0, -55, -89 },
			{ 0, -65, -104 },
			{ 0, -76, -119 },
			{ 0, -88, -134 },
			{ 0, -99, -150 },
			{ 0, -111, -167 },
			{ 0, -124, -183 },
			{ 0, -136, -200 },
			{ 0, -148, -217 },
			{ 0, -161, -233 },
			{ 0, -174, -250 },
			{ 0, -188, -266 },
			{ 0, -202, -281 },
			{ 0, -217, -296 },
			{ 0, -234, -311 },
			{ 0, -255, -325 },
			{ 0, -280, -338 },
			{ 0, -311, -350 },
			{ 0, -348, -361 },
			{ 0, -390, -370 },
			{ 0, -434, -379 },
			{ 0, -478, -386 },
			{ 0, -518, -392 },
			{ 0, -553, -396 },
			{ 0, -581, -399 },
			{ 0, -603, -400 },
			{ 0, -620, -400 },
			{ 0, -633, -400 },
			{ 0, -644, -400 },
			{ 0, -653, -400 },
			{ 0, -661, -400 },
			{ 0, -668, -400 },
			{ 0, -675, -400 },
			{ 0, -681, -400 },
			{ 0, -686, -400 },
			{ 0, -692, -400 },
			{ 0, -696, -400 },
			{ 0, -702, -400 },
		},
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StooperArms', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a gripping arm of the Stooper becomes a weapon: where each of its bones has gone at even shares of the change, 0 (grips) to 1 (sickle or lash).
-- Dependencies: none. Made by tools/stooper/arms_data.py from the model's Stooper.json; do not edit.
-- Public: Arms[side][bone] -> slide, x y z x y z ... in studs, or axis and degrees.

export type Change = { slide: { number }?, axis: { number }?, degrees: { number }? }
local Arms: { [string]: { [string]: Change } } = {
	Left = { -- sickle
		BladeEdge1 = { slide = { 0, 0, 0, -0.021, -0.065, 0.011, -0.039, -0.13, 0.021, -0.053, -0.197, 0.031, -0.065, -0.265, 0.04, -0.077, -0.333, 0.049, -0.089, -0.401, 0.058, -0.104, -0.467, 0.068, -0.123, -0.533, 0.078 } },
		BladeEdge2 = { slide = { 0, 0, 0, -0.061, -0.187, 0.032, -0.118, -0.376, 0.063, -0.17, -0.566, 0.093, -0.219, -0.758, 0.122, -0.266, -0.949, 0.151, -0.312, -1.139, 0.18, -0.359, -1.328, 0.208, -0.408, -1.516, 0.237 } },
		BladeEdge3 = { slide = { 0, 0, 0, -0.089, -0.275, 0.047, -0.143, -0.563, 0.086, -0.188, -0.852, 0.122, -0.272, -1.125, 0.168, -0.265, -1.426, 0.192, -0.127, -1.754, 0.184, -0.077, -2.042, 0.195, -0.094, -2.303, 0.222 } },
		BladeEdge4 = { slide = { 0, 0, 0, -0.123, -0.38, 0.065, -0.212, -0.771, 0.122, -0.256, -1.174, 0.168, -0.263, -1.578, 0.204, -0.241, -1.974, 0.233, -0.203, -2.355, 0.255, -0.159, -2.716, 0.274, -0.123, -3.058, 0.294 } },
		BladeEdge5 = { slide = { 0, 0, 0, -0.165, -0.508, 0.087, -0.299, -1.025, 0.167, -0.384, -1.55, 0.234, -0.416, -2.076, 0.287, -0.39, -2.592, 0.325, -0.306, -3.087, 0.345, -0.168, -3.551, 0.348, 0.021, -3.978, 0.335 } },
		BladeEdge6 = { slide = { 0, 0, 0, -0.207, -0.649, 0.11, -0.383, -1.306, 0.213, -0.5, -1.976, 0.301, -0.527, -2.656, 0.366, -0.435, -3.331, 0.4, -0.201, -3.968, 0.393, 0.186, -4.521, 0.338, 0.716, -4.925, 0.233 } },
		BladeBack1 = { slide = { 0, 0, 0, -0.021, -0.064, 0.011, -0.046, -0.128, 0.023, -0.074, -0.19, 0.036, -0.104, -0.251, 0.049, -0.134, -0.312, 0.062, -0.164, -0.373, 0.075, -0.191, -0.435, 0.088, -0.215, -0.499, 0.099 } },
		BladeBack2 = { slide = { 0, 0, 0, -0.061, -0.187, 0.032, -0.127, -0.372, 0.065, -0.198, -0.556, 0.1, -0.272, -0.739, 0.135, -0.345, -0.923, 0.17, -0.416, -1.109, 0.205, -0.482, -1.297, 0.238, -0.54, -1.489, 0.27 } },
		BladeBack3 = { slide = { 0, 0, 0, -0.091, -0.274, 0.048, -0.217, -0.536, 0.103, -0.35, -0.796, 0.161, -0.436, -1.076, 0.207, -0.604, -1.332, 0.273, -0.886, -1.565, 0.367, -1.059, -1.843, 0.437, -1.141, -2.154, 0.485 } },
		BladeBack4 = { slide = { 0, 0, 0, -0.126, -0.379, 0.066, -0.282, -0.749, 0.139, -0.469, -1.112, 0.219, -0.667, -1.482, 0.303, -0.854, -1.871, 0.385, -1.008, -2.285, 0.461, -1.104, -2.728, 0.525, -1.117, -3.193, 0.568 } },
		BladeBack5 = { slide = { 0, 0, 0, -0.167, -0.509, 0.087, -0.344, -1.016, 0.178, -0.52, -1.53, 0.268, -0.673, -2.063, 0.354, -0.776, -2.621, 0.429, -0.801, -3.204, 0.486, -0.719, -3.8, 0.515, -0.503, -4.376, 0.507 } },
		BladeBack6 = { slide = { 0, 0, 0, -0.208, -0.651, 0.111, -0.385, -1.314, 0.214, -0.502, -1.995, 0.303, -0.527, -2.688, 0.369, -0.431, -3.38, 0.403, -0.188, -4.036, 0.395, 0.214, -4.606, 0.338, 0.764, -5.027, 0.229 } },
		Spines1 = { slide = { 0, 0, 0, -0.001, -0.001, 0.001, -0.026, -0.025, 0.015, -0.078, -0.075, 0.045, -0.143, -0.138, 0.082, -0.208, -0.2, 0.12, -0.26, -0.25, 0.149, -0.286, -0.275, 0.164, -0.286, -0.275, 0.165 } },
		Spines2 = { slide = { 0, 0, 0, -0.001, -0.001, 0, -0.017, -0.034, 0.012, -0.05, -0.1, 0.036, -0.092, -0.183, 0.066, -0.133, -0.266, 0.096, -0.166, -0.332, 0.12, -0.183, -0.365, 0.132, -0.183, -0.366, 0.132 } },
		Spines3 = { slide = { 0, 0, 0, -0.001, 0, 0, -0.038, 0.009, 0.009, -0.111, 0.026, 0.027, -0.204, 0.047, 0.05, -0.296, 0.069, 0.073, -0.37, 0.086, 0.091, -0.406, 0.094, 0.1, -0.407, 0.095, 0.1 } },
		LobeLeft1 = { axis = { 0.953, -0.298, 0.051 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
		LobeLeft2 = { axis = { 0.477, -0.295, -0.828 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
		LobeLeft3 = { axis = { -0.477, 0.003, -0.879 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
		LobeLeft4 = { axis = { -0.953, 0.298, -0.051 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
		LobeLeft5 = { axis = { -0.477, 0.295, 0.828 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
		LobeLeft6 = { axis = { 0.477, -0.003, 0.879 }, degrees = { 0, 2.1, 7.42, 14.5, 21.88, 28.08, 31.64, 32, 32 } },
	},
	Right = { -- lash
		SheathLeft3 = { slide = { 0, 0, 0, 0.004, -0.003, 0.005, 0.099, -0.065, 0.118, 0.194, -0.127, 0.231, 0.198, -0.129, 0.236, 0.198, -0.129, 0.236, 0.198, -0.129, 0.236, 0.198, -0.129, 0.236, 0.198, -0.129, 0.236 } },
		SheathRight3 = { slide = { 0, 0, 0, -0.004, 0.003, -0.005, -0.099, 0.065, -0.118, -0.194, 0.127, -0.231, -0.198, 0.129, -0.236, -0.198, 0.129, -0.236, -0.198, 0.129, -0.236, -0.198, 0.129, -0.236, -0.198, 0.129, -0.236 } },
		SheathBack3 = { slide = { 0, 0, 0, 0.003, 0.002, -0.001, 0.063, 0.039, -0.032, 0.124, 0.077, -0.062, 0.126, 0.079, -0.063, 0.126, 0.079, -0.063, 0.126, 0.079, -0.063, 0.126, 0.079, -0.063, 0.126, 0.079, -0.063 } },
		SheathBelly3 = { slide = { 0, 0, 0, -0.003, -0.002, 0.001, -0.063, -0.039, 0.032, -0.124, -0.077, 0.062, -0.126, -0.079, 0.063, -0.126, -0.079, 0.063, -0.126, -0.079, 0.063, -0.126, -0.079, 0.063, -0.126, -0.079, 0.063 } },
		ThornsLeft3 = { slide = { 0, 0, 0, 0, 0, 0, 0.061, -0.04, 0.073, 0.252, -0.164, 0.3, 0.388, -0.253, 0.462, 0.392, -0.255, 0.466, 0.392, -0.255, 0.466, 0.392, -0.255, 0.466, 0.392, -0.255, 0.466 } },
		ThornsRight3 = { slide = { 0, 0, 0, 0, 0, 0, -0.061, 0.04, -0.073, -0.252, 0.164, -0.3, -0.388, 0.253, -0.462, -0.392, 0.255, -0.466, -0.392, 0.255, -0.466, -0.392, 0.255, -0.466, -0.392, 0.255, -0.466 } },
		SheathLeft4 = { slide = { 0, 0, 0, 0, 0, 0, 0.002, -0.002, 0.003, 0.09, -0.071, 0.105, 0.184, -0.145, 0.214, 0.189, -0.15, 0.221, 0.189, -0.15, 0.221, 0.189, -0.15, 0.221, 0.189, -0.15, 0.221 } },
		SheathRight4 = { slide = { 0, 0, 0, 0, 0, 0, -0.002, 0.002, -0.003, -0.09, 0.071, -0.105, -0.184, 0.145, -0.214, -0.189, 0.15, -0.221, -0.189, 0.15, -0.221, -0.189, 0.15, -0.221, -0.189, 0.15, -0.221 } },
		SheathBack4 = { slide = { 0, 0, 0, 0, 0, 0, 0.002, 0, -0.001, 0.055, -0.005, -0.051, 0.113, -0.011, -0.104, 0.116, -0.011, -0.107, 0.116, -0.011, -0.107, 0.116, -0.011, -0.107, 0.116, -0.011, -0.107 } },
		SheathBelly4 = { slide = { 0, 0, 0, 0, 0, 0, -0.002, 0, 0.001, -0.055, 0.005, 0.051, -0.113, 0.011, 0.104, -0.116, 0.011, 0.107, -0.116, 0.011, 0.107, -0.116, 0.011, 0.107, -0.116, 0.011, 0.107 } },
		ThornsLeft4 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.054, -0.043, 0.063, 0.238, -0.188, 0.278, 0.377, -0.298, 0.439, 0.382, -0.302, 0.446, 0.382, -0.302, 0.446, 0.382, -0.302, 0.446 } },
		ThornsRight4 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.054, 0.043, -0.063, -0.238, 0.188, -0.278, -0.377, 0.298, -0.439, -0.382, 0.302, -0.446, -0.382, 0.302, -0.446, -0.382, 0.302, -0.446 } },
		SheathLeft5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, -0.002, 0.001, 0.046, -0.105, 0.084, 0.099, -0.225, 0.179, 0.103, -0.234, 0.186, 0.103, -0.234, 0.186, 0.103, -0.234, 0.186 } },
		SheathRight5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.001, 0.002, -0.001, -0.046, 0.105, -0.084, -0.099, 0.225, -0.179, -0.103, 0.234, -0.186, -0.103, 0.234, -0.186, -0.103, 0.234, -0.186 } },
		SheathBack5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.001, -0.001, 0.022, -0.034, -0.056, 0.048, -0.073, -0.119, 0.05, -0.076, -0.123, 0.05, -0.076, -0.123, 0.05, -0.076, -0.123 } },
		SheathBelly5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, 0.001, -0.022, 0.034, 0.056, -0.048, 0.073, 0.119, -0.05, 0.076, 0.123, -0.05, 0.076, 0.123, -0.05, 0.076, 0.123 } },
		ThornsLeft5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.027, -0.062, 0.049, 0.13, -0.295, 0.234, 0.211, -0.479, 0.38, 0.215, -0.489, 0.388, 0.215, -0.489, 0.388 } },
		ThornsRight5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.027, 0.062, -0.049, -0.13, 0.295, -0.234, -0.211, 0.479, -0.38, -0.215, 0.489, -0.388, -0.215, 0.489, -0.388 } },
		SheathLeft6 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, 0, 0.001, 0.104, 0.031, 0.068, 0.234, 0.069, 0.152, 0.246, 0.072, 0.16, 0.246, 0.072, 0.16 } },
		SheathRight6 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.001, 0, -0.001, -0.104, -0.031, -0.068, -0.234, -0.069, -0.152, -0.246, -0.072, -0.16, -0.246, -0.072, -0.16 } },
		SheathBack6 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.034, -0.002, -0.052, 0.077, -0.005, -0.116, 0.081, -0.005, -0.122, 0.081, -0.005, -0.122 } },
		SheathBelly6 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.034, 0.002, 0.052, -0.077, 0.005, 0.116, -0.081, 0.005, 0.122, -0.081, 0.005, 0.122 } },
		SheathLeft7 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.172, -0.168, 0.107, 0.404, -0.394, 0.25, 0.431, -0.419, 0.266 } },
		SheathRight7 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.001, 0, -0.032, -0.268, -0.027, -0.076, -0.628, -0.063, -0.081, -0.669, -0.067 } },
		SheathBack7 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.147, -0.213, -0.082, 0.345, -0.5, -0.193, 0.367, -0.532, -0.205 } },
		SheathBelly7 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.001, 0, -0.007, -0.223, 0.162, -0.017, -0.522, 0.38, -0.018, -0.555, 0.405 } },
		TipLeft1 = { slide = { 0, 0, 0, 0.023, -0.07, 0.013, 0.045, -0.141, 0.026, 0.074, -0.208, 0.043, 0.131, -0.264, 0.078, 0.204, -0.311, 0.124, 0.281, -0.358, 0.171, 0.346, -0.41, 0.212, 0.385, -0.473, 0.236 } },
		TipLeft2 = { slide = { 0, 0, 0, 0.066, -0.205, 0.037, 0.13, -0.41, 0.074, 0.182, -0.619, 0.102, 0.235, -0.819, 0.132, 0.292, -1.013, 0.164, 0.351, -1.206, 0.198, 0.413, -1.4, 0.233, 0.478, -1.6, 0.27 } },
		TipLeft3 = { slide = { 0, 0, 0, 0.103, -0.32, 0.059, 0.197, -0.644, 0.112, 0.21, -1.004, 0.112, 0.157, -1.392, 0.07, 0.075, -1.794, 0.008, 0.001, -2.192, -0.048, -0.03, -2.571, -0.076, 0.02, -2.914, -0.052 } },
		TipRight1 = { slide = { 0, 0, 0, 0.023, -0.07, 0.013, 0.045, -0.141, 0.026, 0.061, -0.214, 0.034, 0.05, -0.299, 0.025, 0.022, -0.392, 0.005, -0.009, -0.486, -0.017, -0.029, -0.575, -0.031, -0.024, -0.653, -0.03 } },
		TipRight2 = { slide = { 0, 0, 0, 0.066, -0.205, 0.037, 0.13, -0.41, 0.074, 0.175, -0.625, 0.098, 0.194, -0.86, 0.105, 0.199, -1.106, 0.102, 0.203, -1.353, 0.1, 0.222, -1.59, 0.106, 0.269, -1.808, 0.132 } },
		TipRight3 = { slide = { 0, 0, 0, 0.103, -0.32, 0.059, 0.197, -0.644, 0.112, 0.21, -1.004, 0.112, 0.157, -1.392, 0.07, 0.075, -1.794, 0.008, 0.001, -2.192, -0.048, -0.03, -2.571, -0.076, 0.02, -2.914, -0.052 } },
		TipOver1 = { slide = { 0, 0, 0, 0.023, -0.07, 0.013, 0.045, -0.141, 0.026, 0.063, -0.211, 0.046, 0.063, -0.282, 0.095, 0.051, -0.354, 0.162, 0.036, -0.425, 0.233, 0.03, -0.497, 0.291, 0.041, -0.568, 0.322 } },
		TipOver2 = { slide = { 0, 0, 0, 0.066, -0.205, 0.037, 0.13, -0.41, 0.074, 0.176, -0.622, 0.105, 0.197, -0.84, 0.146, 0.206, -1.061, 0.195, 0.215, -1.281, 0.246, 0.237, -1.498, 0.295, 0.285, -1.707, 0.338 } },
		TipOver3 = { slide = { 0, 0, 0, 0.103, -0.32, 0.059, 0.197, -0.644, 0.112, 0.21, -1.004, 0.112, 0.157, -1.392, 0.07, 0.075, -1.794, 0.008, 0.001, -2.192, -0.048, -0.03, -2.571, -0.076, 0.02, -2.914, -0.052 } },
		TipUnder1 = { slide = { 0, 0, 0, 0.023, -0.07, 0.013, 0.045, -0.141, 0.026, 0.072, -0.211, 0.032, 0.118, -0.28, 0.008, 0.175, -0.349, -0.033, 0.235, -0.419, -0.078, 0.286, -0.488, -0.11, 0.321, -0.558, -0.116 } },
		TipUnder2 = { slide = { 0, 0, 0, 0.066, -0.205, 0.037, 0.13, -0.41, 0.074, 0.181, -0.622, 0.096, 0.232, -0.839, 0.091, 0.284, -1.058, 0.072, 0.339, -1.277, 0.052, 0.398, -1.492, 0.044, 0.461, -1.701, 0.064 } },
		TipUnder3 = { slide = { 0, 0, 0, 0.103, -0.32, 0.059, 0.197, -0.644, 0.112, 0.21, -1.004, 0.112, 0.157, -1.392, 0.07, 0.075, -1.794, 0.008, 0.001, -2.192, -0.048, -0.03, -2.571, -0.076, 0.02, -2.914, -0.052 } },
		BarbRight = { slide = { 0, 0, 0, 0.035, -0.109, 0.02, 0.07, -0.217, 0.04, 0.105, -0.326, 0.06, 0.133, -0.438, 0.075, 0.099, -0.577, 0.051, 0.03, -0.732, 0.003, -0.029, -0.882, -0.038, -0.036, -1.009, -0.045 } },
		BarbLeft = { slide = { 0, 0, 0, 0.065, -0.201, 0.037, 0.129, -0.402, 0.074, 0.194, -0.603, 0.111, 0.25, -0.808, 0.142, 0.236, -1.044, 0.128, 0.181, -1.297, 0.087, 0.137, -1.546, 0.053, 0.154, -1.769, 0.059 } },
		LobeRight1 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.038, 0.101, -0.132, -0.12, 0.318, -0.414, -0.196, 0.519, -0.676, -0.219, 0.581, -0.756, -0.219, 0.581, -0.756, -0.219, 0.581, -0.756 } },
		LobeRight2 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.131, 0.083, -0.072, -0.41, 0.261, -0.226, -0.669, 0.426, -0.368, -0.749, 0.477, -0.412, -0.749, 0.477, -0.412, -0.749, 0.477, -0.412 } },
		LobeRight3 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.131, 0.103, 0.038, -0.41, 0.324, 0.119, -0.669, 0.528, 0.195, -0.749, 0.591, 0.218, -0.749, 0.591, 0.218, -0.749, 0.591, 0.218 } },
		LobeRight4 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.038, 0.141, 0.088, -0.12, 0.444, 0.276, -0.196, 0.724, 0.45, -0.219, 0.81, 0.503, -0.219, 0.81, 0.503, -0.219, 0.81, 0.503 } },
		LobeRight5 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.054, 0.16, 0.028, 0.17, 0.501, 0.087, 0.277, 0.817, 0.142, 0.31, 0.914, 0.159, 0.31, 0.914, 0.159, 0.31, 0.914, 0.159 } },
		LobeRight6 = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.054, 0.14, -0.082, 0.17, 0.438, -0.258, 0.277, 0.715, -0.421, 0.31, 0.8, -0.471, 0.31, 0.8, -0.471, 0.31, 0.8, -0.471 } },
		ArmRight4 = { slide = { 0, 0, 0, 0.063, -0.257, -0.193, 0.125, -0.514, -0.386, 0.188, -0.771, -0.578, 0.251, -1.028, -0.771, 0.314, -1.284, -0.964, 0.376, -1.541, -1.156, 0.439, -1.798, -1.349, 0.502, -2.055, -1.542 } },
		ArmRight5 = { slide = { 0, 0, 0, -0.071, -0.179, -0.066, -0.141, -0.357, -0.133, -0.212, -0.536, -0.199, -0.283, -0.715, -0.266, -0.353, -0.893, -0.332, -0.424, -1.072, -0.398, -0.495, -1.251, -0.465, -0.565, -1.429, -0.531 } },
		ArmRight6 = { slide = { 0, 0, 0, -0.107, -0.075, -0.013, -0.214, -0.15, -0.026, -0.322, -0.226, -0.039, -0.429, -0.301, -0.052, -0.536, -0.376, -0.066, -0.643, -0.451, -0.079, -0.75, -0.527, -0.092, -0.858, -0.602, -0.105 } },
		ArmRight7 = { slide = { 0, 0, 0, 0.009, -0.068, 0.011, 0.017, -0.135, 0.022, 0.026, -0.203, 0.032, 0.035, -0.271, 0.043, 0.043, -0.339, 0.054, 0.052, -0.406, 0.065, 0.06, -0.474, 0.076, 0.069, -0.542, 0.086 } },
		PadRight = { slide = { 0, 0, 0, 0, 0, 0, 0, 0, 0, -0.021, 0.066, -0.012, -0.065, 0.206, -0.037, -0.106, 0.336, -0.061, -0.118, 0.376, -0.068, -0.118, 0.376, -0.068, -0.118, 0.376, -0.068 } },
	},
}

return table.freeze({ Steps = 8, Arms = Arms })
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StooperMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the Stooper moves: feeding on its three sleepers, letting them go, walking, its two arm attacks. Maths only.
-- Dependencies: MotionMath, BoneRig, LegGait, StrikeFlow, EyeCluster, StooperFalls (how a sleeper goes down), StooperArms (how a gripping arm becomes a weapon).
-- Public: StooperMotion.new(parts) -> state; StooperMotion.update(state, dt, input) -> pose, sleepers; StooperMotion.Moves, ReleaseSeconds; lay(sleeper, name, free, breath).
--
-- parts: name -> { parent, pivot, centre, hinge? and what EyeCluster needs }, in studs from the middle sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's Transform. sleepers: Middle, Right, Left -> R15 joint -> degrees; hips, a CFrame about
-- the hip joint in the axes of its root (R is not in it); shrugR and shrugL, studs a shoulder rises;
-- chest, studs the chest alone comes out (its own axes; head and arms stay). state.pearl (0 to 1) at state.pearlAt is the light that runs up out of the sleeper;
-- state.dark and state.fade: how far it is gone into the dark.
-- What stays where it is, whatever the body does: feet on the floor, the head on the head it holds, a pad on the brow of each other one.
-- Letting go is one line of time for each sleeper (CFG.Go), laid down first and only then left; backward, it takes the sleeper up again.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any
local ARMED = require(script.Parent:WaitForChild("StooperArms")) :: any
local GAIT = require(script.Parent:WaitForChild("LegGait")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local EYES = require(script.Parent:WaitForChild("EyeCluster")) :: any
local FALLS = require(script.Parent:WaitForChild("StooperFalls")) :: any

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, hinge: Vector3?, eye: number?, light: number? }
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
	Ebb = 11, -- degrees the end of an arm sways after its blow
	Swing = { Speed = { 10, 9, 8, 7.2, 6.5, 5.9, 5.4, 5 }, Damp = 0.4, Far = 30, Most = 24, Step = { Left = 13, Right = 9 }, Beat = { Left = 0, Right = 2.1 }, Back = 0.25 }, -- the free arms, piece by piece, the same; Back: share of it they swing back, where the first legs are; Step: degrees they swing with the legs, Beat: each at its own moment
	OverHigh = 2.4, Beside = 2.5, -- studs a foot goes up where someone lies on its way, and how far beside them it comes down
	Careful = 1.8, -- times as long as a plain step
	Splay = 1, -- and outward, this share of what it goes higher than a plain step, or its knee meets the long arm
	Floor = -3, -- the ground, in the axes of the root
	TailUp = 5, -- degrees each part of the tail is carried higher as it walks
	Yield = 38, -- degrees a long arm swings forward for each stud of that
	Over = { Lift = 0.4, Ahead = 25 }, -- a weapon while the knee behind it is up: this share of the way to its warning pose, and degrees forward
	Middle = 9, -- where along its length it turns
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
local STILL, DOWN, STAY = Vector3.new(), Vector3.new(0, -1, 0), RIG.Stay
local SEEN = { Studs = 5e-4, Degrees = 0.02 } -- skin and plates keep the turn they have until it differs by this much: nobody sees less
local ROWS = 8 -- rows of swelling skin: 5 in the neck, 3 in the body
local SIDES = { "Left", "Right" }

type Swelling = { name: string, out: Vector3, row: number, last: number } -- last: how far it is out (degrees, for a plate), as its bone has it
type Fold = { name: string, inward: Vector3, ring: number, column: number }
type Plate = { name: string, axis: Vector3, row: number, share: number, keel: boolean, last: number }
type Leg = any -- LegGait's
type Palp = { base: string, tip: string, side: number, row: number, seed: number, rest: Vector3 }
type Strike = { move: string, side: string, aim: number, frame: number } -- one that another cuts short plays on to its end, with the arm that began it
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, world: { [string]: CFrame }, sleepers: { [string]: any },
	swells: { Swelling }, folds: { Fold }, plates: { Plate }, legs: { Leg }, palps: { Palp }, springs: { [string]: any }, limbs: { [string]: any },
	t: number, lung: number, wave: number, meal: number, mealAt: number, mealLong: number, stopped: number, near: boolean, nearFor: number,
	free: { [string]: number }, form: { [string]: number }, shut: { [string]: number }, shown: { [string]: number }, slides: { [string]: Vector3 }, -- form: how far each arm is a weapon; shown: the same as its bones last had it; slides: where that moved the pieces of the arms
	leaving: number, back: number, stride: number, strike: Strike?, blows: { [string]: Strike }, given: { [string]: number }, rows: { { bone: string, centre: Vector3 } },
	pearl: number, pearlAt: Vector3, dark: number, fade: number,
	offsets: { [string]: Vector3 }, seated: { [string]: CFrame }, -- from the parent's pivot to its own
	tail: { Vector3 }, -- degrees each part of the tail bends and turns, this frame
	whip: { number }, -- degrees its shoulders had turned when the wave reaches each part of its tail
	felt: { number }, -- what each row of skin feels of the mouthful, this frame
	eyes: any,
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function StooperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, world = {}, sleepers = { Middle = {}, Right = {}, Left = {} },
		swells = {}, folds = {}, plates = {}, legs = {}, palps = {}, springs = {}, limbs = {},
		t = 0, lung = 0, wave = 0, meal = 0, mealAt = 1.2, mealLong = CFG.Meal[1], stopped = 0, near = false, nearFor = 0,
		free = { Middle = 0, Right = 0, Left = 0 }, form = { Right = 0, Left = 0 }, shut = { Right = 0, Left = 0 }, shown = { Right = 0, Left = 0 }, eyes = EYES.new(parts), slides = {}, leaving = 0, back = 0, stride = 0, strike = nil, blows = {}, given = { Left = 0, Right = 0 }, rows = {},
		pearl = 0, pearlAt = Vector3.new(), dark = 0, fade = 0, offsets = {}, seated = {}, felt = table.create(ROWS, 0), tail = {}, whip = { 0, 0, 0, 0 },
	}
	for key, value in RIG.new(parts) do (state :: any)[key] = value end -- a state is a rig with more in it
	local middle: { [string]: Vector3 }, count: { [string]: number } = {}, {}
	local function gather(key: string, at: Vector3)
		middle[key] = (middle[key] or Vector3.new()) + at
		count[key] = (count[key] or 0) + 1
	end
	for name, part in parts do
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
				table.insert(state.legs, GAIT.leg({ leg, leg .. "Knee", leg .. "Shin", leg .. "Foot" }, if s == 1 then -1 else 1, 2 - n, (3 - n) / 3 + (s - 1) * 0.42)) -- a wave from the back to the front; the other side a little less than half a stride later, so they go in three soft beats of two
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

local place, tilt, stand, soft, swung, bounded = RIG.place, RIG.tilt, RIG.stand, RIG.soft, RIG.swung, RIG.bounded

local function hold(state: State, names: { string }, first: number, second: number, last: number, to: Vector3, way: CFrame, roll: number, knee: CFrame?, give: number?)
	RIG.hold(state, names, first, second, last, to, way, roll, knee, if give and give > 0 then CFG.Taut else nil, give)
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
local KEY_GIVEN = { Left = "givenLeft", Right = "givenRight" }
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
	SickleHigh = shape({ { 0.6, 0.78, -0.15 }, { 0.6, 0.8, -0.02 }, { 0.7, 0.7, 0 }, { 0.75, 0.55, -0.25 }, { 0.72, 0.3, -0.55 }, { 0.6, 0, -0.8 }, { 0.5, -0.2, -0.84 }, { 0.5, -0.2, -0.84 } }), -- higher still, the blade over whoever stands there
	SicklePast = shape({ { 0.42, -0.06, -0.91 }, { 0.33, -0.36, -0.88 }, { 0, -0.68, -0.76 }, { -0.25, -0.58, -0.78 }, { -0.45, -0.42, -0.79 }, { -0.62, -0.24, -0.75 }, { -0.7, -0.1, -0.7 }, { -0.7, -0.1, -0.7 } }),
	Fall = shape({ { 0.6, 0.15, -0.8 }, { 0.5, 0.05, -0.86 }, { 0.35, -0.35, -0.87 }, { 0.2, -0.58, -0.8 }, { 0.08, -0.66, -0.75 }, { 0, -0.68, -0.73 }, { -0.03, -0.68, -0.73 }, { -0.03, -0.68, -0.73 } }),
	Cut = shape({ { 0.45, -0.1, -0.89 }, { 0.36, -0.4, -0.84 }, { 0, -0.75, -0.66 }, { -0.25, -0.66, -0.72 }, { -0.42, -0.55, -0.74 }, { -0.55, -0.42, -0.74 }, { -0.6, -0.32, -0.74 }, { -0.6, -0.32, -0.74 } }),
	-- the lash (right): reaching out before it; high and spread, while its plates run dark
	LashReady = shape({ { 0.76, -0.05, -0.65 }, { 0.69, -0.19, -0.7 }, { 0.23, -0.57, -0.79 }, { 0.07, -0.58, -0.81 }, { 0.37, -0.54, -0.76 }, { 0.59, -0.4, -0.7 }, { 0.61, -0.39, -0.69 }, { 0.61, -0.39, -0.69 } }),
	LashWarn = shape({ { 0.72, 0.67, -0.2 }, { 0.78, 0.55, -0.28 }, { 0.83, -0.19, -0.53 }, { 0.51, -0.73, -0.46 }, { 0.46, -0.79, -0.4 }, { 0.53, -0.76, -0.38 }, { 0.53, -0.76, -0.38 }, { 0.53, -0.76, -0.38 } }),
	LashOut = shape({ { 0.8, 0.1, -0.6 }, { 0.85, 0, -0.5 }, { 0.82, -0.3, -0.48 }, { 0.8, -0.42, -0.42 }, { 0.85, -0.4, -0.3 }, { 0.92, -0.3, -0.2 }, { 0.95, -0.2, -0.1 }, { 0.95, -0.2, -0.1 } }),
	LashCoil = shape({ { 0.66, 0.74, -0.15 }, { 0.62, 0.78, -0.05 }, { 0.65, 0.75, 0.05 }, { 0.65, 0.7, 0.25 }, { 0.55, 0.65, 0.5 }, { 0.4, 0.5, 0.75 }, { 0.25, 0.25, 0.92 }, { 0.25, 0.25, 0.92 } }), -- all of it thrown back over its shoulder
	LashSide = shape({ { 0.75, 0.3, -0.6 }, { 0.85, 0.15, -0.5 }, { 0.93, 0, -0.35 }, { 0.96, -0.08, -0.2 }, { 0.97, -0.1, -0.1 }, { 0.98, -0.08, 0 }, { 0.98, -0.05, 0 }, { 0.98, -0.05, 0 } }),
	-- it comes round at the height of a chest, its end trailing, and swings out past
	LashRound = shape({ { 0.5, -0.1, -0.85 }, { 0.6, -0.35, -0.7 }, { 0.6, -0.6, -0.5 }, { 0.62, -0.62, -0.48 }, { 0.68, -0.5, -0.52 }, { 0.72, -0.35, -0.6 }, { 0.72, -0.2, -0.66 }, { 0.72, -0.2, -0.66 } }),
	LashAcross = shape({ { 0.4, -0.1, -0.9 }, { 0.36, -0.35, -0.85 }, { 0.05, -0.62, -0.78 }, { -0.2, -0.64, -0.74 }, { -0.48, -0.5, -0.72 }, { -0.7, -0.32, -0.62 }, { -0.82, -0.15, -0.55 }, { -0.82, -0.15, -0.55 } }),
	LashPast = shape({ { 0.41, -0.08, -0.9 }, { 0.37, -0.3, -0.87 }, { 0.03, -0.58, -0.8 }, { -0.22, -0.58, -0.78 }, { -0.5, -0.42, -0.75 }, { -0.76, -0.2, -0.62 }, { -0.9, -0.02, -0.42 }, { -0.9, -0.02, -0.42 } }),
	-- high over its own back, the pad looking down at you
	Rear = shape({ { 0.76, 0.22, -0.6 }, { 0.73, 0.48, -0.48 }, { 0.56, 0.7, -0.44 }, { 0.26, 0.68, -0.69 }, { 0.02, 0.36, -0.93 }, { -0.1, -0.08, -1 }, { -0.06, -0.48, -0.88 }, { 0, -0.6, -0.8 } }),
	RearBack = shape({ { 0.75, 0.35, -0.55 }, { 0.68, 0.65, -0.33 }, { 0.46, 0.85, -0.25 }, { 0.18, 0.85, -0.48 }, { 0, 0.52, -0.85 }, { -0.08, 0.1, -1 }, { -0.05, -0.35, -0.93 }, { 0, -0.5, -0.86 } }),
	-- straight out and down
	Reach = shape({ { 0.45, -0.15, -0.85 }, { 0.2, -0.5, -0.85 }, { -0.04, -0.68, -0.74 }, { -0.12, -0.7, -0.72 }, { -0.14, -0.66, -0.75 }, { -0.12, -0.5, -0.86 }, { -0.05, -0.25, -0.95 }, { 0, -0.1, -1 } }),
	-- curled in again with what it holds
	Pull = shape({ { 0.6, 0, -0.75 }, { 0.6, -0.1, -0.75 }, { 0.25, -0.7, -0.65 }, { 0, -0.92, -0.35 }, { -0.1, -0.95, -0.1 }, { -0.12, -0.97, 0.12 }, { -0.2, -0.9, 0.35 }, { -0.25, -0.8, 0.5 } }),
}

---------------------------------------------------------------------------
-- Attacks, 60 frames a second. Each builds up all the way to `strike`, first fast, then slower and tighter: that is what a player reads. The strike
-- runs out of the body through the arm in one wide curve, swings past, and from `next` on another attack may begin.
-- keys: when the first piece of the arm is where (no shape: as it is held between attacks); each piece comes `lag` frames after the one before.
-- soft: frame, how much longer the arm grows, degrees it turns about its own length, spread over its five outer pieces.
-- lean: frame, studs the hump goes down, studs forward, degrees it turns to the side that strikes. form: frame, how far the arm is a weapon: the strike comes when it is one.
-- side: whose weapon it is. rest: how that arm is held between attacks.
---------------------------------------------------------------------------
export type Move = { frames: number, hit: { number }, strike: number, next: number, lag: number, keys: { any }, soft: { { number } }, lean: { { number } }, form: { { number } }, side: string?, rest: string }

local MOVES: { [string]: Move } = {
	Sweep = { -- the lash: out, up and back over its shoulder, while its plates run dark from the shoulder to the tip; then it rolls out and comes round low
		frames = 172, hit = { 82, 100 }, strike = 64, next = 112, lag = 2, side = "Right", rest = "LashReady",
		keys = { { at = 0 }, { at = 17, to = "LashOut" }, { at = 38, to = "LashWarn" }, { at = 62, to = "LashCoil" }, { at = 71, to = "LashSide" }, { at = 78, to = "LashRound" }, { at = 86, to = "LashAcross" }, { at = 98, to = "LashPast" }, { at = 156 } },
		soft = { { 0, 1, 100 }, { 172, 1, 100 } },
		lean = { { 0, 0, 0, 0 }, { 18, 0.5, -0.5, 8 }, { 42, 0.1, -1.1, 17 }, { 63, -0.3, -1.4, 20 }, { 80, 1.1, 0.7, -6 }, { 94, 1.7, 1.5, -20 }, { 110, 1.3, 1.1, -16 }, { 160, 0, 0, 0 } },
		form = { { 0, 1 }, { 26, 0.25 }, { 66, 1 }, { 172, 1 } },
	},
	Reap = { -- the sickle: up high, the blade slides out to its point, and the higher the slower; then it falls and cuts across
		frames = 146, hit = { 66, 84 }, strike = 52, next = 98, lag = 1.6, side = "Left", rest = "SickleReady",
		keys = { { at = 0 }, { at = 24, to = "SickleWarn" }, { at = 51, to = "SickleHigh" }, { at = 62, to = "Fall" }, { at = 72, to = "Cut" }, { at = 84, to = "SicklePast" }, { at = 134 } },
		soft = { { 0, 1, 130 }, { 27, 1, 55 }, { 52, 1, 55 }, { 66, 1, 90 }, { 80, 1, 120 }, { 134, 1, 130 } },
		lean = { { 0, 0, 0, 0 }, { 16, 0.5, -0.3, 6 }, { 36, 0, -0.9, 15 }, { 50, -0.4, -1.3, 18 }, { 67, 1.1, 0.7, -6 }, { 81, 1.7, 1.4, -19 }, { 96, 1.3, 1, -15 }, { 138, 0, 0, 0 } },
		form = { { 0, 1 }, { 20, 0.35 }, { 54, 1 }, { 146, 1 } },
	},
	Grab = { -- to grip, the arm changes back first: high over its back, further and further, then straight out; the pad closes and the arm curls in
		frames = 162, hit = { 78, 90 }, strike = 64, next = 120, lag = 1, rest = "Ready",
		keys = { { at = 0 }, { at = 34, to = "Rear" }, { at = 63, to = "RearBack" }, { at = 78, to = "Reach" }, { at = 88, to = "Reach" }, { at = 118, to = "Pull" }, { at = 156 } },
		soft = { { 0, 1, 0 }, { 64, 0.94, 0 }, { 80, 1.36, 0 }, { 90, 1.34, 0 }, { 118, 1.05, 0 }, { 156, 1, 0 } },
		lean = { { 0, 0, 0, 0 }, { 14, 0.5, 0, 0 }, { 40, 0, -0.6, 0 }, { 64, -0.3, -1, 0 }, { 80, 1.8, 1.1, 0 }, { 92, 1.8, 1, 0 }, { 118, 0.4, 0, 0 }, { 156, 0, 0, 0 } },
		form = { { 0, 1 }, { 42, 0 }, { 128, 0 }, { 162, 0.8 } },
	},
}
StooperMotion.Moves = MOVES
-- its two arms are one pair of scales: while one hangs high the other goes low, and as that one comes down it is lifted for the next strike. Shares of the way there
local SCALES = { Low = 0.45, High = 0.7 }
local LOW = { Left = "Fall", Right = "LashRound" }
local WHIP = { Early = 6, Trunk = 1.1, Tail = { 0.25, 0.35, 0.45, 0.6 }, Later = 4 } -- frames its back turns before its shoulders; how much, against each degree of theirs; its tail too, each part these frames after the one before
local AIM = { rad(-20), rad(12) } -- how far an arm turns outward and inward of straight ahead; further out it would go through a leg, so the creature turns

-- Between two directions, evenly.
local function mix(a: Vector3, b: Vector3, u: number): Vector3
	if u <= 0 or a == b then return a elseif u >= 1 then return b end
	local axis, angle = MM.align(a, b):ToAxisAngle()
	return CFrame.fromAxisAngle(axis, angle * u) * a
end

-- Where a piece of the arm points, how much longer it is and how far it turns. Worked out once for each whole frame; between two of them it goes straight.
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
	local f = whole - move.lag * (k - 1)
	known = { way = FLOW.way(move.keys, SHAPES, SHAPES[move.rest][k], f, k), long = FLOW.at(move.soft, f, 2), roll = FLOW.at(move.soft, f, 3) }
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
-- The same in the sleeper's own axes, for others that lay theirs down.
function StooperMotion.headGone(name: string, free: number): Vector3
	return FACING[name]:Inverse() * headGone(name, free)
end
StooperMotion.LayTimes = CFG.Go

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
-- Where the head of a sleeper is in this pose, from the middle of its root part (an R15 body).
function StooperMotion.headOf(s: any): CFrame
	local w, n = s.W, s.N
	return CFrame.new(0, -1, 0) * s.hips * CFrame.new(0, 0.4, 0) * CFrame.Angles(rad(w[1]), rad(w[2]), rad(w[3])) * CFrame.new(0, 1.6, 0) * CFrame.Angles(rad(n[1]), rad(n[2]), rad(n[3])) * CFrame.new(0, 0.5, 0)
end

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
			GAIT.step(leg, leg.spot, CFG.StepTime, CFG.StepHigh)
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
			state.strike, state.blows[s.side] = s, s
		end
		s.frame = input.frame or 0
	end
	local strike = state.strike
	local sink, out, twist, early, poise = 0, 0, 0, 0, 0
	local whip = state.whip
	for k = 1, #TAIL do whip[k] = 0 end
	for _, name in SIDES do
		local b = state.blows[name]
		if not b then
			soft(state, KEY_GIVEN[name], 0, 16, dt)
			continue
		end
		local m = MOVES[b.move]
		local on = moving ~= nil
		if b ~= strike then
			b.frame = math.min(b.frame + 60 * dt, m.frames)
			on = on and b.frame < m.frames
		end
		local act = soft(state, KEY_GIVEN[name], if on then 1 else 0, if state.given[if name == "Left" then "Right" else "Left"] > 0.05 then 12 else 16, dt)
		state.given[name] = act
		if act <= 0 then continue end
		local side = act * (if name == "Right" then -1 else 1)
		sink += FLOW.at(m.lean, b.frame, 2) * act
		out += FLOW.at(m.lean, b.frame, 3) * act
		twist += FLOW.at(m.lean, b.frame, 4) * side
		early += FLOW.at(m.lean, b.frame + WHIP.Early, 4) * side -- its back leads
		for k = 1, #TAIL do whip[k] += FLOW.at(m.lean, b.frame - WHIP.Later * k, 4) * side end
		if b == strike then poise = act * MM.swell(b.frame, 0.4 * m.strike, m.strike, m.strike, m.strike + 8) end -- it holds its breath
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
	local stood, fore, up = GAIT.tread(state, CFG, over, input.turn or 0, input.lying, dt)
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
	sink, out, twist, early = sink * tied, out * tied, twist * tied, early * tied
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
	place(state, "Trunk", CFrame.Angles(rad(-0.6 * echo - 0.7 * haul + 1.5 * bow + 1.2 * sink - 3 * rear + 0.7 * L.Nose * firm * nose - 1.6 * L.Rock * heave * sin(2 * gait - 2.6)), rad(-WHIP.Trunk * early - 1.2 * walk * sin(gait - 0.7) + CFG.Turn.Trunk * turning), rad(-1.2 * shift)))
	-- the tail drags after the hump, each part after the one before it
	local T = CFG.Trail
	local aheadX, aheadY = hump.X, hump.Y
	local tail = state.tail
	for k, name in TAIL do
		local x, y = swung(state, KEY_X[name], aheadX, T.Speed[k], T.Damp, dt), swung(state, KEY_Y[name], aheadY, T.Speed[k], T.Damp, dt)
		local yaw, nod = bounded(T.Yaw * (x - aheadX), T.Most), bounded(T.Nod * (y - aheadY), T.Most)
		aheadX, aheadY = x, y
		yaw -= WHIP.Tail[k] * whip[k] * tied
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
			local blow = state.blows[name]
			if blow and moving and (blow == strike or blow.frame < MOVES[blow.move].frames) then
				goal = FLOW.at(MOVES[blow.move].form, blow.frame, 2)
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
			local strike, other = state.blows[name], state.blows[if name == "Left" then "Right" else "Left"]
			local mine = if strike then state.given[name] else 0
			local low, high = 0, 0
			if other then
				local m, f = MOVES[other.move], other.frame
				local act = state.given[other.side]
				low = SCALES.Low * act * MM.swell(f, 4, m.strike, m.strike, m.hit[1] + 4)
				high = SCALES.High * act * MM.swell(f, m.hit[1] - 6, m.hit[2] + 6, m.hit[2] + 14, m.frames)
			end
			local aim = 0
			if strike then -- it draws back the same way every time and turns toward you only as it strikes
				local m = MOVES[strike.move]
				aim = math.clamp(strike.aim * mirror, AIM[1], AIM[2]) * mirror * MM.between(strike.frame, m.strike, m.hit[1])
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
						way = mix(mix(way, mix(SHAPES[weapon][k], SHAPES[aside][k], 1 - lift), math.min(1, armed * 2)), SHAPES[warning][k], math.max(warned[name], CFG.Over.Lift * over, high))
						if low > 0 then way = mix(way, SHAPES[LOW[name]][k], low) end
						roll = (if name == "Right" then 100 else 130 - 75 * math.max(warned[name], high) - 40 * low) * MM.smooth(armed * 2)
					end
					way = sway * way
					if knee > 0 then way = yield * way end
					if over > 0 then way = ahead * way end
				end
				local grown = 1
				if strike and mine > 0 then
					local to, l, turn = strikeDirection(MOVES[strike.move], strike.frame, k)
					local ebb = CFG.Ebb * k / 8 * MM.between(strike.frame, MOVES[strike.move].hit[2] + 4, MOVES[strike.move].hit[2] + 34) -- the blow is spent: it goes on swaying as it comes back
					if ebb > 0 then to = CFrame.Angles(rad(ebb * sin(2.6 * state.t - 0.5 * k)), 0, rad(0.8 * ebb * sin(1.9 * state.t - 0.5 * k + index))) * to end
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

	-- its eyes: they find you one after another, light up in that order as a strike builds, and go out one by one as it leaves
	local wind = if strike and moving then FLOW.drawn(strike.frame, 0, moving.strike, moving.hit[2]) else 0
	local seen = if look and near then parts.Head.pivot + state.world.Head:PointToObjectSpace(look) else nil
	EYES.update(state.eyes, dt, state.pose, seen, wind, 1 - MM.between(state.leaving, CFG.Away[2] - 2, CFG.Away[2] - 0.7))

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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StooperRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the Stooper: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from stooper-v3/Stooper.json with its hinges; do not edit.
-- Public: StooperRig.Parts (what StooperMotion.new takes).
return {
	Parts = {
		ArmLeft1 = { parent = "Hump", pivot = Vector3.new(-0.9334, 10.3418, 8.5133), centre = Vector3.new(-1.1973, 10.276, 8.3475), along = Vector3.new(-1.4443, -0.3148, -0.8923) },
		ArmLeft2 = { parent = "ArmLeft1", pivot = Vector3.new(-2.3777, 10.0271, 7.621), centre = Vector3.new(-3.5956, 9.5196, 6.7204), along = Vector3.new(-2.2029, -1.3815, -1.9164) },
		ArmLeft3 = { parent = "ArmLeft2", pivot = Vector3.new(-4.5806, 8.6456, 5.7046), centre = Vector3.new(-4.9874, 7.2397, 4.6308), along = Vector3.new(-0.5431, -2.676, -1.9662) },
		ArmLeft4 = { parent = "ArmLeft3", pivot = Vector3.new(-5.1237, 5.9696, 3.7384), centre = Vector3.new(-4.6907, 5.1763, 3.3539), along = Vector3.new(0.9604, -1.4538, -0.6662) },
		ArmLeft5 = { parent = "ArmLeft4", pivot = Vector3.new(-4.1633, 4.5157, 3.0722), centre = Vector3.new(-3.5201, 4.1066, 2.9816), along = Vector3.new(1.1204, -0.7645, -0.1187) },
		ArmLeft6 = { parent = "ArmLeft5", pivot = Vector3.new(-3.0428, 3.7512, 2.9535), centre = Vector3.new(-3.0373, 3.4176, 2.9994), along = Vector3.new(-0.0936, -0.6899, 0.1044) },
		ArmLeft7 = { parent = "ArmLeft6", pivot = Vector3.new(-3.1364, 3.0613, 3.0579), centre = Vector3.new(-3.2437, 2.7888, 3.11), along = Vector3.new(-0.1972, -0.5206, 0.0945) },
		ArmRight1 = { parent = "Hump", pivot = Vector3.new(1.4028, 10.3077, 8.3478), centre = Vector3.new(1.6288, 10.2685, 8.1621), along = Vector3.new(1.2221, -0.2142, -1.0026) },
		ArmRight2 = { parent = "ArmRight1", pivot = Vector3.new(2.6249, 10.0935, 7.3451), centre = Vector3.new(3.671, 9.688, 6.3594), along = Vector3.new(1.9191, -1.1736, -2.0532) },
		ArmRight3 = { parent = "ArmRight2", pivot = Vector3.new(4.544, 8.9199, 5.2919), centre = Vector3.new(4.9338, 7.7405, 4.3351), along = Vector3.new(0.6351, -2.6014, -1.9517) },
		ArmRight4 = { parent = "ArmRight3", pivot = Vector3.new(5.179, 6.3185, 3.3402), centre = Vector3.new(4.8537, 5.3685, 2.9777), along = Vector3.new(-0.7156, -1.8094, -0.672) },
		ArmRight5 = { parent = "ArmRight4", pivot = Vector3.new(4.4635, 4.5092, 2.6682), centre = Vector3.new(3.8738, 4.1084, 2.58), along = Vector3.new(-1.0856, -0.7618, -0.1328) },
		ArmRight6 = { parent = "ArmRight5", pivot = Vector3.new(3.3779, 3.7474, 2.5354), centre = Vector3.new(3.3923, 3.4185, 2.5816), along = Vector3.new(0.0876, -0.6858, 0.1095) },
		ArmRight7 = { parent = "ArmRight6", pivot = Vector3.new(3.4655, 3.0616, 2.6449), centre = Vector3.new(3.5453, 2.8593, 2.6832), along = Vector3.new(0.1934, -0.5208, 0.1009) },
		BarbLeft = { parent = "ArmRight7", pivot = Vector3.new(3.5959, 3.017, 2.7159), centre = Vector3.new(3.472, 2.9094, 2.6343) },
		BarbRight = { parent = "ArmRight7", pivot = Vector3.new(3.6803, 2.7544, 2.764), centre = Vector3.new(3.4794, 2.8733, 2.6383) },
		BladeBack1 = { parent = "ArmLeft7", pivot = Vector3.new(-3.2561, 3.2486, 3.0713), centre = Vector3.new(-3.2562, 2.9315, 3.0985) },
		BladeBack2 = { parent = "ArmLeft7", pivot = Vector3.new(-3.2823, 3.0994, 3.091), centre = Vector3.new(-3.1818, 3.1713, 3.0584) },
		BladeBack3 = { parent = "ArmLeft7", pivot = Vector3.new(-3.3011, 2.9928, 3.1051), centre = Vector3.new(-2.9528, 2.8639, 3.0243) },
		BladeBack4 = { parent = "ArmLeft7", pivot = Vector3.new(-3.3235, 2.8649, 3.122), centre = Vector3.new(-2.9848, 2.8078, 3.0375) },
		BladeBack5 = { parent = "ArmLeft7", pivot = Vector3.new(-3.351, 2.7085, 3.1426), centre = Vector3.new(-3.1208, 2.8073, 3.0735) },
		BladeBack6 = { parent = "ArmLeft7", pivot = Vector3.new(-3.381, 2.538, 3.1651), centre = Vector3.new(-3.6751, 2.7325, 3.226) },
		BladeEdge1 = { parent = "ArmLeft7", pivot = Vector3.new(-2.981, 3.1475, 3.0074), centre = Vector3.new(-3.1651, 2.899, 3.0773) },
		BladeEdge2 = { parent = "ArmLeft7", pivot = Vector3.new(-3.0476, 3.0131, 3.0365), centre = Vector3.new(-3.08, 3.1291, 3.0351) },
		BladeEdge3 = { parent = "ArmLeft7", pivot = Vector3.new(-3.0953, 2.9172, 3.0573), centre = Vector3.new(-3.4327, 2.9281, 3.1453) },
		BladeEdge4 = { parent = "ArmLeft7", pivot = Vector3.new(-3.1524, 2.802, 3.0822), centre = Vector3.new(-3.4185, 2.7162, 3.1598) },
		BladeEdge5 = { parent = "ArmLeft7", pivot = Vector3.new(-3.2223, 2.6612, 3.1127), centre = Vector3.new(-3.3315, 2.5614, 3.1501) },
		BladeEdge6 = { parent = "ArmLeft7", pivot = Vector3.new(-3.2985, 2.5076, 3.146), centre = Vector3.new(-3.5406, 2.726, 3.1911) },
		Chest = { parent = "Hump", pivot = Vector3.new(0.2, 11.3109, 6.3312), centre = Vector3.new(0.1241, 10.6309, 5.1269) },
		Eye1_1 = { parent = "Head", pivot = Vector3.new(-0.0086, 2.6445, -2.2464), centre = Vector3.new(-0.0086, 2.6538, -2.1807), eye = 1, most = 3, looks = Vector3.new(-0.0636, -0.131, -0.9893) },
		Eye1_2 = { parent = "Eye1_1", pivot = Vector3.new(0.0025, 2.6588, -2.106), centre = Vector3.new(0.0101, 2.6606, -2.0814), eye = 1, most = 6, looks = Vector3.new(-0.0636, -0.131, -0.9893) },
		Eye1_3 = { parent = "Eye1_2", pivot = Vector3.new(0.0235, 2.665, -2.036), centre = Vector3.new(0.0158, 2.6738, -1.9964), eye = 1, most = 6, looks = Vector3.new(-0.0636, -0.131, -0.9893) },
		Eye1_4 = { parent = "Eye1_3", pivot = Vector3.new(-0.0023, 2.6893, -1.9393), centre = Vector3.new(0.0003, 2.6934, -1.914), eye = 1, most = 6, looks = Vector3.new(-0.0636, -0.131, -0.9893) },
		Eye2 = { parent = "Head", pivot = Vector3.new(0.4674, 2.6088, -1.8409), centre = Vector3.new(0.3857, 2.6074, -1.6972), eye = 2, most = 8, looks = Vector3.new(0.4911, 0.0139, -0.871) },
		Eye3 = { parent = "Head", pivot = Vector3.new(-0.4853, 2.6216, -1.8697), centre = Vector3.new(-0.4283, 2.6059, -1.741), eye = 3, most = 8, looks = Vector3.new(-0.4014, 0.1081, -0.9095) },
		Eye4 = { parent = "Head", pivot = Vector3.new(0.2426, 2.3044, -1.8923), centre = Vector3.new(0.2243, 2.3508, -1.7867), eye = 4, most = 8, looks = Vector3.new(0.1535, -0.3997, -0.9037) },
		Eye5 = { parent = "Head", pivot = Vector3.new(-0.3124, 2.9047, -1.917), centre = Vector3.new(-0.2766, 2.8723, -1.8373), eye = 5, most = 8, looks = Vector3.new(-0.3829, 0.3527, -0.8538) },
		Eye6 = { parent = "Head", pivot = Vector3.new(0.2624, 2.8916, -2.0844), centre = Vector3.new(0.2332, 2.8831, -2.0147), eye = 6, most = 8, looks = Vector3.new(0.3866, 0.1096, -0.9157) },
		Eye7 = { parent = "Head", pivot = Vector3.new(-0.2151, 2.3406, -1.9489), centre = Vector3.new(-0.2034, 2.3631, -1.8933), eye = 7, most = 8, looks = Vector3.new(-0.1947, -0.3712, -0.9079) },
		Head = { parent = "Neck6", pivot = Vector3.new(0.08, 4.85, 3.5), centre = Vector3.new(0.0624, 3.7907, -0.0874) },
		Hump = { parent = "Root", pivot = Vector3.new(0.2, 11.7614, 9.5526), centre = Vector3.new(0.0837, 11.1831, 9.6876) },
		Keel1Left = { parent = "Head", pivot = Vector3.new(-0.0954, 5.8332, 3.6801), centre = Vector3.new(-0.5488, 5.39, 2.4432), hinge = Vector3.new(0.843, 0.5378, -0.0149) },
		Keel1Right = { parent = "Head", pivot = Vector3.new(0.2632, 5.8277, 3.6813), centre = Vector3.new(0.7138, 5.3911, 2.464), hinge = Vector3.new(0.8377, -0.5451, -0.0328) },
		Keel2Left = { parent = "Head", pivot = Vector3.new(-0.3227, 5.6468, 2.357), centre = Vector3.new(-0.6046, 4.9213, 1.2744), hinge = Vector3.new(0.7684, 0.602, -0.2171) },
		Keel2Right = { parent = "Head", pivot = Vector3.new(0.4992, 5.6336, 2.3618), centre = Vector3.new(0.7813, 4.9162, 1.2776), hinge = Vector3.new(0.7478, -0.6248, 0.2245) },
		Keel3Left = { parent = "Head", pivot = Vector3.new(-0.3659, 5.1855, 1.1563), centre = Vector3.new(-0.6007, 4.365, 0.1185), hinge = Vector3.new(0.7665, 0.6026, -0.2222) },
		Keel3Right = { parent = "Head", pivot = Vector3.new(0.5441, 5.1709, 1.1617), centre = Vector3.new(0.7724, 4.3561, 0.113), hinge = Vector3.new(0.7457, -0.6253, 0.2299) },
		Keel4Left = { parent = "Head", pivot = Vector3.new(-0.358, 4.6139, 0.0047), centre = Vector3.new(-0.4525, 3.7559, -1.0741), hinge = Vector3.new(0.7812, 0.5868, -0.2133) },
		Keel4Right = { parent = "Head", pivot = Vector3.new(0.5358, 4.6001, 0.0097), centre = Vector3.new(0.6307, 3.774, -1.0202), hinge = Vector3.new(0.761, -0.6099, 0.221) },
		Knead1A = { parent = "Head", pivot = Vector3.new(0.0419, 2.2707, -1.8951), centre = Vector3.new(-0.0105, 2.3613, -1.416) },
		Knead1B = { parent = "Head", pivot = Vector3.new(-0.8021, 2.7038, -0.6858), centre = Vector3.new(-0.7417, 2.7776, -0.712) },
		Knead1C = { parent = "Head", pivot = Vector3.new(-0.9309, 3.6101, 1.5832), centre = Vector3.new(-0.8226, 3.697, 1.5373) },
		Knead1D = { parent = "Head", pivot = Vector3.new(0.0419, 4.1213, 2.4786), centre = Vector3.new(0.0234, 4.1495, 2.561) },
		Knead1E = { parent = "Head", pivot = Vector3.new(0.8849, 3.6739, 1.5045), centre = Vector3.new(0.9085, 3.6427, 1.4443) },
		Knead1F = { parent = "Head", pivot = Vector3.new(1.019, 2.7196, -0.7664), centre = Vector3.new(0.8137, 2.7907, -0.6398) },
		Knead2A = { parent = "Head", pivot = Vector3.new(0.0015, 1.7238, -1.2094), centre = Vector3.new(-0.005, 1.8407, -1.1349) },
		Knead2B = { parent = "Head", pivot = Vector3.new(-1.0417, 1.9964, -0.6981), centre = Vector3.new(-0.8873, 2.0756, -0.4627) },
		Knead2C = { parent = "Head", pivot = Vector3.new(-1.2529, 2.5426, 0.8549), centre = Vector3.new(-0.911, 2.5382, 0.6757) },
		Knead2D = { parent = "Head", pivot = Vector3.new(0.0015, 2.8588, 1.1943), centre = Vector3.new(-0.0217, 2.7152, 1.1217) },
		Knead2E = { parent = "Head", pivot = Vector3.new(0.955, 2.6011, 0.6726), centre = Vector3.new(0.9046, 2.5285, 0.649) },
		Knead2F = { parent = "Head", pivot = Vector3.new(0.9516, 2.0513, -0.6417), centre = Vector3.new(0.9345, 2.0829, -0.4873) },
		Knead3A = { parent = "Head", pivot = Vector3.new(-0, 1.2505, -1.2085), centre = Vector3.new(-0.0133, 1.2504, -0.9972) },
		Knead3B = { parent = "Head", pivot = Vector3.new(-1.0212, 1.3639, -0.6786), centre = Vector3.new(-0.884, 1.373, -0.5207) },
		Knead3C = { parent = "Head", pivot = Vector3.new(-0.9328, 1.5886, 0.625), centre = Vector3.new(-0.8595, 1.5152, 0.5424) },
		Knead3D = { parent = "Head", pivot = Vector3.new(-0, 1.6714, 1.0663), centre = Vector3.new(0.0258, 1.6168, 0.9567) },
		Knead3E = { parent = "Head", pivot = Vector3.new(1.0615, 1.5548, 0.703), centre = Vector3.new(0.8765, 1.5042, 0.5409) },
		Knead3F = { parent = "Head", pivot = Vector3.new(0.855, 1.3926, -0.5778), centre = Vector3.new(0.8942, 1.3618, -0.4818) },
		Leg1Left = { parent = "Hump", pivot = Vector3.new(-1.7102, 10.2836, 10.535), centre = Vector3.new(-2.6317, 10.435, 9.322) },
		Leg1LeftFoot = { parent = "Leg1LeftShin", pivot = Vector3.new(-5.55, -0.6, 4), centre = Vector3.new(-5.259, -2.4672, 3.8443) },
		Leg1LeftKnee = { parent = "Leg1Left", pivot = Vector3.new(-3, 10.7926, 8.0899), centre = Vector3.new(-4.2354, 7.3739, 7.2869) },
		Leg1LeftShin = { parent = "Leg1LeftKnee", pivot = Vector3.new(-4.3, 1.939, 5.8), centre = Vector3.new(-4.4889, 1.6409, 5.5572) },
		Leg1Right = { parent = "Hump", pivot = Vector3.new(2.2803, 10.3066, 10.5485), centre = Vector3.new(2.9837, 10.4404, 9.3566) },
		Leg1RightFoot = { parent = "Leg1RightShin", pivot = Vector3.new(5.95, -0.6, 4), centre = Vector3.new(5.6599, -2.4647, 3.8441) },
		Leg1RightKnee = { parent = "Leg1Right", pivot = Vector3.new(3.4, 10.7808, 8.1771), centre = Vector3.new(4.6303, 7.3504, 7.3134) },
		Leg1RightShin = { parent = "Leg1RightKnee", pivot = Vector3.new(4.7, 1.7791, 5.8), centre = Vector3.new(4.8873, 1.5142, 5.5608) },
		Leg2Left = { parent = "Trunk", pivot = Vector3.new(-0.8582, 9.1409, 12.5197), centre = Vector3.new(-2.7542, 9.6627, 11.2866) },
		Leg2LeftFoot = { parent = "Leg2LeftShin", pivot = Vector3.new(-7.35, -0.6, 10.2), centre = Vector3.new(-7.0574, -2.4628, 10.0388) },
		Leg2LeftKnee = { parent = "Leg2Left", pivot = Vector3.new(-3.96, 10.3514, 10.239), centre = Vector3.new(-5.5242, 6.793, 10.7232) },
		Leg2LeftShin = { parent = "Leg2LeftKnee", pivot = Vector3.new(-6.1, 2.3007, 10.6), centre = Vector3.new(-6.3055, 1.8963, 10.5396) },
		Leg2Right = { parent = "Trunk", pivot = Vector3.new(1.3778, 9.0829, 12.4569), centre = Vector3.new(3.1305, 9.5736, 11.3824) },
		Leg2RightFoot = { parent = "Leg2RightShin", pivot = Vector3.new(7.75, -0.6, 10.2), centre = Vector3.new(7.4579, -2.46, 10.0393) },
		Leg2RightKnee = { parent = "Leg2Right", pivot = Vector3.new(4.36, 10.1962, 10.4626), centre = Vector3.new(5.9172, 6.688, 10.7769) },
		Leg2RightShin = { parent = "Leg2RightKnee", pivot = Vector3.new(6.5, 1.939, 10.6), centre = Vector3.new(6.7196, 1.5707, 10.5351) },
		Leg3Left = { parent = "Trunk", pivot = Vector3.new(-0.4932, 6.2626, 14.4568), centre = Vector3.new(-2.1277, 6.852, 13.7173) },
		Leg3LeftFoot = { parent = "Leg3LeftShin", pivot = Vector3.new(-6.55, -0.6, 18.2), centre = Vector3.new(-6.2601, -2.463, 18.032) },
		Leg3LeftKnee = { parent = "Leg3Left", pivot = Vector3.new(-3.32, 7.6123, 13.201), centre = Vector3.new(-4.7601, 4.5527, 15.3635) },
		Leg3LeftShin = { parent = "Leg3LeftKnee", pivot = Vector3.new(-5.3, 1.6679, 16.9), centre = Vector3.new(-5.4991, 1.3657, 17.0811) },
		Leg3Right = { parent = "Trunk", pivot = Vector3.new(1.0064, 6.2434, 14.4041), centre = Vector3.new(2.5464, 7.1559, 13.5469) },
		Leg3RightFoot = { parent = "Leg3RightShin", pivot = Vector3.new(6.95, -0.6, 18.2), centre = Vector3.new(6.6609, -2.4583, 18.0326) },
		Leg3RightKnee = { parent = "Leg3Right", pivot = Vector3.new(3.72, 8.1438, 12.9232), centre = Vector3.new(5.1602, 4.8373, 15.2997) },
		Leg3RightShin = { parent = "Leg3RightKnee", pivot = Vector3.new(5.7, 2.3007, 16.9), centre = Vector3.new(5.8707, 1.9589, 17.0456) },
		Light1 = { parent = "Eye1_4", pivot = Vector3.new(0.0014, 2.6945, -1.9093), centre = Vector3.new(0.0034, 2.6988, -1.8771), light = 1, rise = Vector3.new(-0.0021, -0.0042, -0.032) },
		Light2 = { parent = "Eye2", pivot = Vector3.new(0.3364, 2.6057, -1.594), centre = Vector3.new(0.3228, 2.6053, -1.5698), light = 2, rise = Vector3.new(0.0136, 0.0004, -0.0241) },
		Light3 = { parent = "Eye3", pivot = Vector3.new(-0.3894, 2.5924, -1.6532), centre = Vector3.new(-0.3808, 2.5899, -1.6319), light = 3, rise = Vector3.new(-0.0093, 0.0025, -0.021) },
		Light4 = { parent = "Eye4", pivot = Vector3.new(0.2096, 2.3895, -1.7169), centre = Vector3.new(0.2068, 2.3968, -1.7003), light = 4, rise = Vector3.new(0.0028, -0.0073, -0.0166) },
		Light5 = { parent = "Eye5", pivot = Vector3.new(-0.2488, 2.8486, -1.7851), centre = Vector3.new(-0.2429, 2.8432, -1.772), light = 5, rise = Vector3.new(-0.0059, 0.0054, -0.0131) },
		Light6 = { parent = "Eye6", pivot = Vector3.new(0.2132, 2.8758, -1.9657), centre = Vector3.new(0.2094, 2.8747, -1.9579), light = 6, rise = Vector3.new(0.0034, 0.001, -0.008) },
		Light7 = { parent = "Eye7", pivot = Vector3.new(-0.1986, 2.3803, -1.856), centre = Vector3.new(-0.1967, 2.384, -1.847), light = 7, rise = Vector3.new(-0.0019, -0.0037, -0.009) },
		LobeLeft1 = { parent = "PadLeft", pivot = Vector3.new(-3.4039, 2.3864, 3.5442), centre = Vector3.new(-3.5647, 1.9387, 3.8478) },
		LobeLeft2 = { parent = "PadLeft", pivot = Vector3.new(-3.1066, 2.2632, 3.3827), centre = Vector3.new(-3.0783, 1.6602, 3.5954) },
		LobeLeft3 = { parent = "PadLeft", pivot = Vector3.new(-3.1066, 2.2026, 3.0278), centre = Vector3.new(-3.088, 1.6094, 3.0252) },
		LobeLeft4 = { parent = "PadLeft", pivot = Vector3.new(-3.4039, 2.2651, 2.8345), centre = Vector3.new(-3.5574, 1.7294, 2.7056) },
		LobeLeft5 = { parent = "PadLeft", pivot = Vector3.new(-3.7011, 2.3882, 2.9961), centre = Vector3.new(-4.0843, 1.8796, 2.9704) },
		LobeLeft6 = { parent = "PadLeft", pivot = Vector3.new(-3.7011, 2.4488, 3.3509), centre = Vector3.new(-4.0352, 1.9985, 3.5225) },
		LobeRight1 = { parent = "PadRight", pivot = Vector3.new(3.7277, 2.3902, 3.1393), centre = Vector3.new(3.8908, 1.9264, 3.457) },
		LobeRight2 = { parent = "PadRight", pivot = Vector3.new(4.0255, 2.4488, 2.9456), centre = Vector3.new(4.3529, 2.0182, 3.1187) },
		LobeRight3 = { parent = "PadRight", pivot = Vector3.new(4.0255, 2.3843, 2.5915), centre = Vector3.new(4.4065, 1.872, 2.5723) },
		LobeRight4 = { parent = "PadRight", pivot = Vector3.new(3.7277, 2.2613, 2.4309), centre = Vector3.new(3.8824, 1.7106, 2.3) },
		LobeRight5 = { parent = "PadRight", pivot = Vector3.new(3.43, 2.2026, 2.6245), centre = Vector3.new(3.4079, 1.6299, 2.6279) },
		LobeRight6 = { parent = "PadRight", pivot = Vector3.new(3.43, 2.2671, 2.9787), centre = Vector3.new(3.3988, 1.6691, 3.1976) },
		Neck1 = { parent = "Chest", pivot = Vector3.new(0.203, 9.526, 4.514), centre = Vector3.new(0.1345, 9.2908, 4.2444) },
		Neck2 = { parent = "Neck1", pivot = Vector3.new(0.1812, 8.5672, 3.6016), centre = Vector3.new(0.222, 8.0295, 3.1984) },
		Neck3 = { parent = "Neck2", pivot = Vector3.new(0.148, 7.5393, 2.9517), centre = Vector3.new(0.1702, 7.0274, 2.9135) },
		Neck4 = { parent = "Neck3", pivot = Vector3.new(0.1408, 6.5732, 2.8903), centre = Vector3.new(0.0756, 6.219, 3.0859) },
		Neck5 = { parent = "Neck4", pivot = Vector3.new(0.0949, 5.8388, 3.229), centre = Vector3.new(0.047, 5.4915, 3.3409) },
		Neck6 = { parent = "Neck5", pivot = Vector3.new(0.0793, 5.3066, 3.4614), centre = Vector3.new(0.0987, 5.0665, 3.4392) },
		PadLeft = { parent = "ArmLeft7", pivot = Vector3.new(-3.4492, 2.1848, 3.2135), centre = Vector3.new(-3.4084, 2.322, 3.1915) },
		PadRight = { parent = "ArmRight7", pivot = Vector3.new(3.7722, 2.1848, 2.8107), centre = Vector3.new(3.7259, 2.3362, 2.7838) },
		Palp1Left = { parent = "Neck1", pivot = Vector3.new(-0.3, 9.4, 4.3), centre = Vector3.new(-0.9287, 9.6645, 4.1714) },
		Palp1LeftTip = { parent = "Palp1Left", pivot = Vector3.new(-1.4, 9.9, 4.1), centre = Vector3.new(-1.4683, 9.0524, 3.2996) },
		Palp1Right = { parent = "Neck1", pivot = Vector3.new(0.7, 9.4, 4.3), centre = Vector3.new(1.3287, 9.6645, 4.1714) },
		Palp1RightTip = { parent = "Palp1Right", pivot = Vector3.new(1.8, 9.9, 4.1), centre = Vector3.new(1.8683, 9.0524, 3.2996) },
		Palp2Left = { parent = "Neck2", pivot = Vector3.new(-0.3, 8.15, 3.88), centre = Vector3.new(-0.9287, 8.4145, 3.7514) },
		Palp2LeftTip = { parent = "Palp2Left", pivot = Vector3.new(-1.4, 8.65, 3.68), centre = Vector3.new(-1.4683, 7.8024, 2.8796) },
		Palp2Right = { parent = "Neck2", pivot = Vector3.new(0.7, 8.15, 3.88), centre = Vector3.new(1.3287, 8.4145, 3.7514) },
		Palp2RightTip = { parent = "Palp2Right", pivot = Vector3.new(1.8, 8.65, 3.68), centre = Vector3.new(1.8683, 7.8024, 2.8796) },
		Palp3Left = { parent = "Neck3", pivot = Vector3.new(-0.3, 6.9, 3.46), centre = Vector3.new(-0.9287, 7.1645, 3.3314) },
		Palp3LeftTip = { parent = "Palp3Left", pivot = Vector3.new(-1.4, 7.4, 3.26), centre = Vector3.new(-1.4683, 6.5524, 2.4596) },
		Palp3Right = { parent = "Neck3", pivot = Vector3.new(0.7, 6.9, 3.46), centre = Vector3.new(1.3287, 7.1645, 3.3314) },
		Palp3RightTip = { parent = "Palp3Right", pivot = Vector3.new(1.8, 7.4, 3.26), centre = Vector3.new(1.8683, 6.5524, 2.4596) },
		Plate10Left = { parent = "Hump", pivot = Vector3.new(-1.3072, 12.8611, 11.2416), centre = Vector3.new(-1.3263, 11.0829, 12.8598), hinge = Vector3.new(-0.7667, -0.5937, -0.2443) },
		Plate10Right = { parent = "Hump", pivot = Vector3.new(1.3408, 13.0076, 11.3016), centre = Vector3.new(1.625, 10.835, 12.8864), hinge = Vector3.new(-0.8235, 0.5251, 0.2147) },
		Plate11Left = { parent = "Hump", pivot = Vector3.new(-1.9642, 12.9933, 8.8056), centre = Vector3.new(-2.4096, 11.8292, 10.7854), hinge = Vector3.new(-0.5796, -0.8137, 0.0441) },
		Plate11Mid = { parent = "Hump", pivot = Vector3.new(0.1381, 13.9867, 8.7447), centre = Vector3.new(0.0551, 13.6468, 11.4821), hinge = Vector3.new(-1, -0.0016, 0.0003) },
		Plate11Right = { parent = "Hump", pivot = Vector3.new(2.0667, 13.0764, 8.801), centre = Vector3.new(2.5129, 11.7251, 11.0187), hinge = Vector3.new(-0.5569, 0.8293, -0.0459) },
		Plate12Left = { parent = "Hump", pivot = Vector3.new(-1.5667, 13.3919, 6.7865), centre = Vector3.new(-1.8528, 13.1889, 8.6966), hinge = Vector3.new(-0.7621, -0.6286, 0.1553) },
		Plate12Right = { parent = "Hump", pivot = Vector3.new(1.5414, 13.5761, 6.7407), centre = Vector3.new(1.9152, 13.3082, 8.8081), hinge = Vector3.new(-0.8183, 0.5578, -0.1388) },
		Plate13Left = { parent = "Hump", pivot = Vector3.new(-1.8649, 12.1302, 5.3404), centre = Vector3.new(-2.7105, 12.3255, 7.2696), hinge = Vector3.new(-0.5795, -0.6906, 0.4326) },
		Plate13Mid = { parent = "Hump", pivot = Vector3.new(0.1412, 12.9378, 4.8287), centre = Vector3.new(0.0316, 14.2357, 6.4045), hinge = Vector3.new(-1, -0.001, 0.0008) },
		Plate13Right = { parent = "Hump", pivot = Vector3.new(2.0031, 12.1984, 5.2976), centre = Vector3.new(2.7908, 12.3365, 7.1468), hinge = Vector3.new(-0.5613, 0.701, -0.4399) },
		Plate14Left = { parent = "Chest", pivot = Vector3.new(-1.0571, 11.4343, 4.0245), centre = Vector3.new(-1.6658, 12.2486, 5.0659), hinge = Vector3.new(-0.7745, -0.4439, 0.4507) },
		Plate14Right = { parent = "Chest", pivot = Vector3.new(1.1718, 11.5253, 3.9317), centre = Vector3.new(1.7981, 12.1638, 4.9815), hinge = Vector3.new(-0.8369, 0.383, -0.3911) },
		Plate15Left = { parent = "Chest", pivot = Vector3.new(-0.8908, 10.0935, 3.7448), centre = Vector3.new(-1.9005, 10.7757, 4.4795), hinge = Vector3.new(-0.648, -0.2901, 0.7043) },
		Plate15Mid = { parent = "Chest", pivot = Vector3.new(0.1698, 10.296, 3.3685), centre = Vector3.new(0.0738, 11.9596, 3.465), hinge = Vector3.new(-1, 0.0048, -0.0063) },
		Plate15Right = { parent = "Chest", pivot = Vector3.new(1.1645, 10.1092, 3.707), centre = Vector3.new(2.1082, 10.7309, 4.445), hinge = Vector3.new(-0.6342, 0.3009, -0.7122) },
		Plate7Left = { parent = "Tail1", pivot = Vector3.new(-0.6753, 6.9277, 14.9914), centre = Vector3.new(-0.8645, 4.7272, 15.3706), hinge = Vector3.new(-0.6572, -0.3439, -0.6708) },
		Plate7Mid = { parent = "Tail1", pivot = Vector3.new(0.1749, 7.0526, 15.2162), centre = Vector3.new(0.1592, 4.8949, 16.0669), hinge = Vector3.new(-0.9999, 0.0036, 0.0112) },
		Plate7Right = { parent = "Tail1", pivot = Vector3.new(0.9552, 6.9399, 15.0151), centre = Vector3.new(1.1411, 4.9703, 15.3427), hinge = Vector3.new(-0.6419, 0.3515, 0.6815) },
		Plate8Left = { parent = "Trunk", pivot = Vector3.new(-0.6354, 9.0807, 14.4261), centre = Vector3.new(-0.7537, 6.9818, 15.0854), hinge = Vector3.new(-0.8303, -0.3349, -0.4455) },
		Plate8Right = { parent = "Trunk", pivot = Vector3.new(0.8322, 9.122, 14.4805), centre = Vector3.new(1.041, 7.0044, 15.052), hinge = Vector3.new(-0.8865, 0.2808, 0.3677) },
		Plate9Left = { parent = "Trunk", pivot = Vector3.new(-1.2629, 10.8316, 12.9186), centre = Vector3.new(-1.3975, 8.8973, 13.9318), hinge = Vector3.new(-0.5899, -0.6422, -0.4895) },
		Plate9Mid = { parent = "Trunk", pivot = Vector3.new(0.1579, 11.3161, 13.2801), centre = Vector3.new(0.0945, 9.1927, 15.0539), hinge = Vector3.new(-1, 0.0023, 0.0026) },
		Plate9Right = { parent = "Trunk", pivot = Vector3.new(1.4624, 10.8744, 12.951), centre = Vector3.new(1.6477, 8.7123, 14.0291), hinge = Vector3.new(-0.5697, 0.6542, 0.4974) },
		Root = { pivot = Vector3.new(-0, 0, 0), centre = Vector3.new(-0, 0, 0) },
		SheathBack3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.1445, 7.103, 3.8097) },
		SheathBack4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(4.9518, 5.5034, 2.9856) },
		SheathBack5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(4.0287, 4.1797, 2.5402) },
		SheathBack6 = { parent = "ArmRight6", pivot = Vector3.new(3.3336, 3.4334, 2.5728), centre = Vector3.new(3.4818, 3.2956, 2.5212) },
		SheathBack7 = { parent = "ArmRight7", pivot = Vector3.new(3.5758, 2.7836, 2.7002), centre = Vector3.new(3.4654, 2.991, 2.7118) },
		SheathBelly3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.0379, 7.0862, 3.8916) },
		SheathBelly4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(4.854, 5.4862, 3.0704) },
		SheathBelly5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(3.9291, 4.1992, 2.6484) },
		SheathBelly6 = { parent = "ArmRight6", pivot = Vector3.new(3.3336, 3.4334, 2.5728), centre = Vector3.new(3.39, 3.3324, 2.6872) },
		SheathBelly7 = { parent = "ArmRight7", pivot = Vector3.new(3.5758, 2.7836, 2.7002), centre = Vector3.new(3.5314, 2.9981, 2.6056) },
		SheathLeft3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.1658, 7.0403, 3.9378) },
		SheathLeft4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(4.9724, 5.421, 3.1206) },
		SheathLeft5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(4.0724, 4.149, 2.6801) },
		SheathLeft6 = { parent = "ArmRight6", pivot = Vector3.new(3.3336, 3.4334, 2.5728), centre = Vector3.new(3.508, 3.2762, 2.6787) },
		SheathLeft7 = { parent = "ArmRight7", pivot = Vector3.new(3.5758, 2.7836, 2.7002), centre = Vector3.new(3.5213, 3.0053, 2.6736) },
		SheathRight3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.0165, 7.149, 3.7636) },
		SheathRight4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(4.8334, 5.5685, 2.9353) },
		SheathRight5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(3.8854, 4.2299, 2.5085) },
		SheathRight6 = { parent = "ArmRight6", pivot = Vector3.new(3.3336, 3.4334, 2.5728), centre = Vector3.new(3.3638, 3.3519, 2.5297) },
		SheathRight7 = { parent = "ArmRight7", pivot = Vector3.new(3.5758, 2.7836, 2.7002), centre = Vector3.new(3.4712, 2.9887, 2.6408) },
		Spines1 = { parent = "ArmLeft4", pivot = Vector3.new(-4.725, 5.1328, 3.3165), centre = Vector3.new(-4.655, 5.1892, 3.3207) },
		Spines2 = { parent = "ArmLeft5", pivot = Vector3.new(-3.4833, 4.1023, 2.9598), centre = Vector3.new(-3.698, 4.2703, 2.9996) },
		Spines3 = { parent = "ArmLeft6", pivot = Vector3.new(-3.0011, 3.434, 2.9902), centre = Vector3.new(-3.0734, 3.4076, 3.0063) },
		Swell1Left = { parent = "Neck6", pivot = Vector3.new(-0.4214, 5.1416, 3.4859), centre = Vector3.new(-0.4604, 5.3124, 3.4198) },
		Swell1Right = { parent = "Neck6", pivot = Vector3.new(0.5786, 5.144, 3.4858), centre = Vector3.new(0.6082, 5.2872, 3.4315) },
		Swell1Under = { parent = "Neck6", pivot = Vector3.new(0.0786, 5.18, 3.9845), centre = Vector3.new(0.0655, 5.4441, 3.972) },
		Swell1Upper = { parent = "Neck6", pivot = Vector3.new(0.0786, 5.1056, 2.9872), centre = Vector3.new(0.0664, 5.1686, 2.9281) },
		Swell2Left = { parent = "Neck5", pivot = Vector3.new(-0.409, 5.7514, 3.2709), centre = Vector3.new(-0.4135, 5.7749, 3.2494) },
		Swell2Right = { parent = "Neck5", pivot = Vector3.new(0.5904, 5.7207, 3.2861), centre = Vector3.new(0.5907, 5.7377, 3.2686) },
		Swell2Under = { parent = "Neck5", pivot = Vector3.new(0.0907, 5.9581, 3.7265), centre = Vector3.new(0.0603, 5.9931, 3.7206) },
		Swell2Upper = { parent = "Neck5", pivot = Vector3.new(0.0907, 5.514, 2.8305), centre = Vector3.new(0.0576, 5.5359, 2.8086) },
		Swell3Left = { parent = "Neck3", pivot = Vector3.new(-0.3585, 6.5978, 2.8829), centre = Vector3.new(-0.3048, 6.59, 2.9573) },
		Swell3Right = { parent = "Neck3", pivot = Vector3.new(0.6401, 6.5486, 2.8978), centre = Vector3.new(0.5716, 6.6108, 2.9625) },
		Swell3Under = { parent = "Neck3", pivot = Vector3.new(0.1408, 6.7182, 3.3688), centre = Vector3.new(0.1389, 6.6865, 3.354) },
		Swell3Upper = { parent = "Neck3", pivot = Vector3.new(0.1408, 6.4282, 2.4118), centre = Vector3.new(0.1327, 6.474, 2.5172) },
		Swell4Left = { parent = "Neck2", pivot = Vector3.new(-0.3523, 7.7232, 3.0178), centre = Vector3.new(-0.3285, 7.7253, 3.0788) },
		Swell4Right = { parent = "Neck2", pivot = Vector3.new(0.6477, 7.7195, 3.0163), centre = Vector3.new(0.6476, 7.7206, 3.0703) },
		Swell4Under = { parent = "Neck2", pivot = Vector3.new(0.1477, 7.532, 3.4799), centre = Vector3.new(0.176, 7.5058, 3.4958) },
		Swell4Upper = { parent = "Neck2", pivot = Vector3.new(0.1477, 7.9107, 2.5543), centre = Vector3.new(0.1806, 7.9497, 2.6357) },
		Swell5Left = { parent = "Neck1", pivot = Vector3.new(-0.3023, 8.9245, 3.9311), centre = Vector3.new(-0.4664, 8.9721, 3.92) },
		Swell5Right = { parent = "Neck1", pivot = Vector3.new(0.6974, 8.9062, 3.9143), centre = Vector3.new(0.8339, 8.8693, 3.8411) },
		Swell5Under = { parent = "Neck1", pivot = Vector3.new(0.1975, 8.5767, 4.2905), centre = Vector3.new(0.1947, 8.4433, 4.3951) },
		Swell5Upper = { parent = "Neck1", pivot = Vector3.new(0.1975, 9.2541, 3.5549), centre = Vector3.new(0.183, 9.3148, 3.4026) },
		Swell6Left = { parent = "Chest", pivot = Vector3.new(-1.204, 9.8537, 5.0079), centre = Vector3.new(-1.5854, 10.1672, 4.9479) },
		Swell6Right = { parent = "Chest", pivot = Vector3.new(1.604, 9.8537, 5.0079), centre = Vector3.new(1.9076, 10.1382, 5.0054) },
		Swell6Under = { parent = "Chest", pivot = Vector3.new(0.2, 9.4416, 5.5048), centre = Vector3.new(0.1932, 9.4961, 5.6585) },
		Swell7Left = { parent = "Chest", pivot = Vector3.new(-1.912, 10.5818, 6.2834), centre = Vector3.new(-2.1628, 10.8857, 6.0767) },
		Swell7Right = { parent = "Chest", pivot = Vector3.new(2.312, 10.5818, 6.2834), centre = Vector3.new(2.4343, 10.7482, 6.1316) },
		Swell7Under = { parent = "Chest", pivot = Vector3.new(0.2, 9.7179, 6.7839), centre = Vector3.new(0.2135, 9.8428, 6.941) },
		Swell8Left = { parent = "Hump", pivot = Vector3.new(-2.0708, 11.1003, 8.4764), centre = Vector3.new(-2.3354, 11.4416, 8.5247) },
		Swell8Right = { parent = "Hump", pivot = Vector3.new(2.4708, 11.1003, 8.4764), centre = Vector3.new(2.5711, 11.2838, 8.5251) },
		Swell8Under = { parent = "Hump", pivot = Vector3.new(0.2, 10.0037, 8.5663), centre = Vector3.new(0.196, 10.1524, 8.7853) },
		Tail1 = { parent = "Trunk", pivot = Vector3.new(0.2019, 5.4616, 15.0219), centre = Vector3.new(0.1495, 3.4003, 15.4553) },
		Tail2 = { parent = "Tail1", pivot = Vector3.new(0.1774, 1.7812, 15.8991), centre = Vector3.new(0.0805, 0.1612, 16.6697) },
		Tail3 = { parent = "Tail2", pivot = Vector3.new(0.062, -1.2444, 17.5809), centre = Vector3.new(-0.0155, -1.883, 18.6025) },
		TailEnd = { parent = "Tail3", pivot = Vector3.new(-0.028, -2.4343, 19.533), centre = Vector3.new(-0.0882, -2.5583, 20.2341) },
		ThornsLeft3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.1815, 6.8498, 3.7128) },
		ThornsLeft4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(5.0141, 5.7408, 3.1618) },
		ThornsLeft5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(4.4178, 4.4975, 2.6836) },
		ThornsRight3 = { parent = "ArmRight3", pivot = Vector3.new(5.0557, 7.5357, 4.1307), centre = Vector3.new(5.1289, 6.9269, 3.6581) },
		ThornsRight4 = { parent = "ArmRight4", pivot = Vector3.new(4.9241, 5.2695, 2.9147), centre = Vector3.new(5.008, 5.8064, 3.115) },
		ThornsRight5 = { parent = "ArmRight5", pivot = Vector3.new(3.817, 4.0829, 2.5482), centre = Vector3.new(4.3165, 4.4432, 2.6238) },
		TipLeft1 = { parent = "ArmRight7", pivot = Vector3.new(3.5069, 3.2241, 2.6636), centre = Vector3.new(3.5956, 2.6915, 2.7086) },
		TipLeft2 = { parent = "ArmRight7", pivot = Vector3.new(3.5528, 2.863, 2.6849), centre = Vector3.new(3.4922, 2.8441, 2.6458) },
		TipLeft3 = { parent = "ArmRight7", pivot = Vector3.new(3.6465, 2.5226, 2.7373), centre = Vector3.new(3.7412, 2.8789, 2.8057) },
		TipOver1 = { parent = "ArmRight7", pivot = Vector3.new(3.4075, 3.1967, 2.6885), centre = Vector3.new(3.5954, 2.6794, 2.7145) },
		TipOver2 = { parent = "ArmRight7", pivot = Vector3.new(3.4878, 2.8269, 2.7079), centre = Vector3.new(3.4665, 2.8398, 2.645) },
		TipOver3 = { parent = "ArmRight7", pivot = Vector3.new(3.6348, 2.5122, 2.7438), centre = Vector3.new(3.7004, 2.8898, 2.839) },
		TipRight1 = { parent = "ArmRight7", pivot = Vector3.new(3.3889, 3.1721, 2.587), centre = Vector3.new(3.5801, 2.6619, 2.6981) },
		TipRight2 = { parent = "ArmRight7", pivot = Vector3.new(3.4821, 2.7928, 2.6382), centre = Vector3.new(3.4492, 2.8302, 2.618) },
		TipRight3 = { parent = "ArmRight7", pivot = Vector3.new(3.636, 2.5023, 2.7301), centre = Vector3.new(3.6967, 2.8466, 2.7765) },
		TipUnder1 = { parent = "ArmRight7", pivot = Vector3.new(3.4883, 3.1995, 2.5621), centre = Vector3.new(3.601, 2.6803, 2.7054) },
		TipUnder2 = { parent = "ArmRight7", pivot = Vector3.new(3.5471, 2.8289, 2.6152), centre = Vector3.new(3.4808, 2.8403, 2.6227) },
		TipUnder3 = { parent = "ArmRight7", pivot = Vector3.new(3.6477, 2.5127, 2.7236), centre = Vector3.new(3.7541, 2.8917, 2.7551) },
		Trunk = { parent = "Hump", pivot = Vector3.new(0.2, 9.7514, 12.8788), centre = Vector3.new(0.1587, 7.6096, 13.9849) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number? } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.ElderMotion', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.ElderRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the Elder: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from elder-walker-v2/ElderWalker.json with its hinges; do not edit.
-- Public: ElderRig.Parts (what ElderMotion.new takes).
return {
	Parts = {
		BowLeft = { parent = "Chest", pivot = Vector3.new(-1.4278, 2.8636, -3.1465), centre = Vector3.new(-1.7336, 0.6478, -7.8292) },
		BowLeftRim = { parent = "BowLeft", pivot = Vector3.new(-3.8241, 3.5121, -11.8718), centre = Vector3.new(-4.7719, 2.4837, -15.7986) },
		BowRight = { parent = "Chest", pivot = Vector3.new(9.8552, 2.9159, -3.5382), centre = Vector3.new(7.8295, 0.6951, -8.0476) },
		BowRightRim = { parent = "BowRight", pivot = Vector3.new(8.0014, 3.4543, -11.3928), centre = Vector3.new(5.5255, 2.2475, -15.5124) },
		Chest = { parent = "Waist", pivot = Vector3.new(3.0584, 4.0179, -2.6102), centre = Vector3.new(1.6099, 6.7621, -3.8922) },
		Eye1_1 = { parent = "Head", pivot = Vector3.new(0.5572, 5.8404, -19.5436), centre = Vector3.new(0.584, 5.7958, -19.3119), eye = 1, most = 3, looks = Vector3.new(-0.1426, 0.1896, -0.9715) },
		Eye1_2 = { parent = "Eye1_1", pivot = Vector3.new(0.6454, 5.7038, -19.0564), centre = Vector3.new(0.668, 5.6786, -18.9727), eye = 1, most = 6, looks = Vector3.new(-0.1426, 0.1896, -0.9715) },
		Eye1_3 = { parent = "Eye1_2", pivot = Vector3.new(0.6956, 5.6548, -18.8073), centre = Vector3.new(0.6869, 5.6684, -18.6565), eye = 1, most = 6, looks = Vector3.new(-0.1426, 0.1896, -0.9715) },
		Eye1_4 = { parent = "Eye1_3", pivot = Vector3.new(0.6861, 5.6785, -18.4395), centre = Vector3.new(0.7106, 5.6498, -18.3544), eye = 1, most = 6, looks = Vector3.new(-0.1426, 0.1896, -0.9715) },
		Eye2 = { parent = "Head", pivot = Vector3.new(2.3324, 5.4023, -18.6241), centre = Vector3.new(2.0635, 5.2383, -18.0914), eye = 2, most = 8, looks = Vector3.new(0.4345, 0.2709, -0.859) },
		Eye3 = { parent = "Head", pivot = Vector3.new(0.0211, 4.3143, -19.952), centre = Vector3.new(0.0921, 4.2907, -19.4341), eye = 3, most = 8, looks = Vector3.new(-0.1339, 0.0398, -0.9902) },
		Eye4 = { parent = "Head", pivot = Vector3.new(1.3297, 4.4976, -19.649), centre = Vector3.new(1.3068, 4.5106, -19.2122), eye = 4, most = 8, looks = Vector3.new(0.0498, -0.0291, -0.9983) },
		Eye5 = { parent = "Head", pivot = Vector3.new(-0.0126, 7.0837, -18.8443), centre = Vector3.new(0.0577, 6.9555, -18.5087), eye = 5, most = 8, looks = Vector3.new(-0.1899, 0.3551, -0.9153) },
		Eye6 = { parent = "Head", pivot = Vector3.new(1.6667, 6.5759, -18.6628), centre = Vector3.new(1.6068, 6.4515, -18.3893), eye = 6, most = 8, looks = Vector3.new(0.1983, 0.4019, -0.894) },
		Eye7 = { parent = "Head", pivot = Vector3.new(0.9957, 7.0183, -18.7218), centre = Vector3.new(0.9568, 6.9074, -18.4889), eye = 7, most = 8, looks = Vector3.new(0.1475, 0.4266, -0.8923) },
		Eye8 = { parent = "Head", pivot = Vector3.new(-0.7089, 5.8911, -19.2115), centre = Vector3.new(-0.6353, 5.8179, -19.0164), eye = 8, most = 8, looks = Vector3.new(-0.3298, 0.3343, -0.8829) },
		ForelegLeft = { parent = "Chest", pivot = Vector3.new(1.1837, 4.3115, -2.8805), centre = Vector3.new(-6.6589, 9.2378, -5.9257) },
		ForelegLeftClaw = { parent = "ForelegLeftWrist", pivot = Vector3.new(-11.3912, -9.4743, -24.6742), centre = Vector3.new(-10.4808, -11.3579, -24.9756) },
		ForelegLeftElbow = { parent = "ForelegLeft", pivot = Vector3.new(-10.3537, 10.0779, -10.067), centre = Vector3.new(-11.6973, 4.5833, -15.4128) },
		ForelegLeftWrist = { parent = "ForelegLeftElbow", pivot = Vector3.new(-12.5131, -1.2864, -20.2316), centre = Vector3.new(-11.8232, -5.8816, -22.7307) },
		ForelegRight = { parent = "Chest", pivot = Vector3.new(3.822, 5.4982, -3.675), centre = Vector3.new(7.2108, 9.341, -6.0161) },
		ForelegRightClaw = { parent = "ForelegRightWrist", pivot = Vector3.new(11.3912, -9.4743, -24.6742), centre = Vector3.new(10.5841, -11.4194, -24.8718) },
		ForelegRightElbow = { parent = "ForelegRight", pivot = Vector3.new(10.351, 10.0775, -10.0687), centre = Vector3.new(11.7497, 4.571, -15.363) },
		ForelegRightWrist = { parent = "ForelegRightElbow", pivot = Vector3.new(12.5131, -1.2864, -20.2316), centre = Vector3.new(11.8379, -5.9049, -22.7234) },
		Head = { parent = "Hood", pivot = Vector3.new(-0, 9.2, -15.9), centre = Vector3.new(0.6558, 6.3229, -18.1667) },
		Hood = { parent = "Neck", pivot = Vector3.new(-0.2841, 10.8813, -12.1032), centre = Vector3.new(-0.3209, 10.5882, -15.9203) },
		Knead1A = { parent = "Head", pivot = Vector3.new(-0.025, 6.5459, -18.9376), centre = Vector3.new(-0.5389, 7.0325, -18.1894) },
		Knead1B = { parent = "Head", pivot = Vector3.new(-2.7498, 6.3246, -17.8908), centre = Vector3.new(-2.3885, 6.2284, -17.4916) },
		Knead1C = { parent = "Head", pivot = Vector3.new(-2.7801, 6.2885, -15.2446), centre = Vector3.new(-2.257, 6.2549, -15.5142) },
		Knead1D = { parent = "Head", pivot = Vector3.new(-0.025, 6.625, -14.5796), centre = Vector3.new(-0.1586, 6.3154, -14.4705) },
		Knead1E = { parent = "Head", pivot = Vector3.new(2.9214, 5.9699, -15.1522), centre = Vector3.new(2.2402, 6.2836, -15.6443) },
		Knead1F = { parent = "Head", pivot = Vector3.new(2.8172, 6.1211, -17.9474), centre = Vector3.new(2.4693, 6.7087, -17.0858) },
		Knead2A = { parent = "Head", pivot = Vector3.new(-0.052, 3.8435, -19.5928), centre = Vector3.new(-0.3859, 2.9301, -19.8004) },
		Knead2B = { parent = "Head", pivot = Vector3.new(-2.419, 3.844, -18.447), centre = Vector3.new(-2.637, 3.4959, -18.4187) },
		Knead2C = { parent = "Head", pivot = Vector3.new(-2.2559, 3.8439, -16.2398), centre = Vector3.new(-2.5124, 3.5116, -16.1182) },
		Knead2D = { parent = "Head", pivot = Vector3.new(-0.052, 3.8426, -14.9231), centre = Vector3.new(-0.1344, 3.485, -14.9355) },
		Knead2E = { parent = "Head", pivot = Vector3.new(2.5264, 3.8225, -16.059), centre = Vector3.new(2.455, 3.4821, -16.1524) },
		Knead2F = { parent = "Head", pivot = Vector3.new(2.4843, 3.8436, -18.5287), centre = Vector3.new(2.616, 3.1985, -18.2549) },
		Knead3A = { parent = "Head", pivot = Vector3.new(-0.08, 0.5945, -20.6284), centre = Vector3.new(-0.1724, 0.68, -20.0028) },
		Knead3B = { parent = "Head", pivot = Vector3.new(-2.6191, 0.6259, -19.2861), centre = Vector3.new(-2.1372, 0.7389, -19.0353) },
		Knead3C = { parent = "Head", pivot = Vector3.new(-2.4116, 0.886, -16.9341), centre = Vector3.new(-2.0787, 0.6378, -17.0967) },
		Knead3D = { parent = "Head", pivot = Vector3.new(-0.08, 0.0982, -15.1862), centre = Vector3.new(-0.0793, 0.6149, -16.0835) },
		Knead3E = { parent = "Head", pivot = Vector3.new(1.7656, 0.96, -17.1688), centre = Vector3.new(1.9505, 0.609, -17.1241) },
		Knead3F = { parent = "Head", pivot = Vector3.new(2.3865, 0.7373, -19.251), centre = Vector3.new(2.0179, 0.7722, -18.9013) },
		LanceLowerLeft1 = { parent = "Neck", pivot = Vector3.new(-1, 6.2, -15.6), centre = Vector3.new(-1.5958, 5.3911, -16.8511) },
		LanceLowerLeft2 = { parent = "LanceLowerLeft1", pivot = Vector3.new(-2.3282, 4.3809, -18.3888), centre = Vector3.new(-3.0216, 3.1975, -19.7935) },
		LanceLowerLeft3 = { parent = "LanceLowerLeft2", pivot = Vector3.new(-3.7669, 1.8, -21.2195), centre = Vector3.new(-4.4598, 0.1457, -22.6466) },
		LanceLowerLeft4 = { parent = "LanceLowerLeft3", pivot = Vector3.new(-4.9542, -1.3888, -24.0169), centre = Vector3.new(-4.8473, -2.454, -25.202) },
		LanceLowerLeft5 = { parent = "LanceLowerLeft4", pivot = Vector3.new(-4.5725, -3.4318, -26.3517), centre = Vector3.new(-4.2309, -4.5748, -27.4952) },
		LanceLowerLeft6 = { parent = "LanceLowerLeft5", pivot = Vector3.new(-3.9343, -5.8997, -28.6625), centre = Vector3.new(-3.5959, -7.861, -30.143) },
		LanceLowerLeftClaw = { parent = "LanceLowerLeft6", pivot = Vector3.new(-3.4, -9, -31), centre = Vector3.new(-3.4284, -10.5125, -31.2172) },
		LanceLowerRight1 = { parent = "Neck", pivot = Vector3.new(0.8, 6.2, -15.6), centre = Vector3.new(1.4849, 5.1536, -16.4785) },
		LanceLowerRight2 = { parent = "LanceLowerRight1", pivot = Vector3.new(2.3259, 3.8545, -17.557), centre = Vector3.new(3.1181, 2.3811, -18.5387) },
		LanceLowerRight3 = { parent = "LanceLowerRight2", pivot = Vector3.new(3.9671, 0.6338, -19.5297), centre = Vector3.new(4.7657, -1.3217, -20.538) },
		LanceLowerRight4 = { parent = "LanceLowerRight3", pivot = Vector3.new(5.3549, -2.9504, -21.5557), centre = Vector3.new(5.3354, -3.4916, -22.5046) },
		LanceLowerRight5 = { parent = "LanceLowerRight4", pivot = Vector3.new(5.1705, -3.8167, -23.4609), centre = Vector3.new(4.9346, -4.2252, -24.4343) },
		LanceLowerRight6 = { parent = "LanceLowerRight5", pivot = Vector3.new(4.7348, -4.8396, -25.4255), centre = Vector3.new(4.5214, -5.9576, -26.6841) },
		LanceLowerRightClaw = { parent = "LanceLowerRight6", pivot = Vector3.new(4.4, -6.6, -27.4), centre = Vector3.new(4.3546, -7.912, -27.8404) },
		LanceUpperLeft1 = { parent = "Neck", pivot = Vector3.new(-0.9, 7.2, -15), centre = Vector3.new(-1.6607, 7.3447, -16.7898) },
		LanceUpperLeft2 = { parent = "LanceUpperLeft1", pivot = Vector3.new(-2.6004, 7.5077, -19.0007), centre = Vector3.new(-3.4692, 7.4225, -21.0047) },
		LanceUpperLeft3 = { parent = "LanceUpperLeft2", pivot = Vector3.new(-4.3671, 7.1988, -23.0155), centre = Vector3.new(-5.2309, 6.6579, -25.0304) },
		LanceUpperLeft4 = { parent = "LanceUpperLeft3", pivot = Vector3.new(-5.9687, 5.9703, -26.995), centre = Vector3.new(-6.311, 4.8895, -28.8457) },
		LanceUpperLeft5 = { parent = "LanceUpperLeft4", pivot = Vector3.new(-6.5347, 3.649, -30.6802), centre = Vector3.new(-6.7163, 2.1625, -32.4964) },
		LanceUpperLeft6 = { parent = "LanceUpperLeft5", pivot = Vector3.new(-6.9329, 0.5669, -34.3301), centre = Vector3.new(-7.228, -1.685, -36.6489) },
		LanceUpperLeftClaw = { parent = "LanceUpperLeft6", pivot = Vector3.new(-7.4, -3, -38), centre = Vector3.new(-7.4338, -4.6973, -38.4894) },
		LanceUpperRight1 = { parent = "Neck", pivot = Vector3.new(0.8, 7.2, -15), centre = Vector3.new(1.6955, 7.7924, -16.3431) },
		LanceUpperRight2 = { parent = "LanceUpperRight1", pivot = Vector3.new(2.8042, 8.5098, -18.006), centre = Vector3.new(3.8236, 8.8989, -19.5049) },
		LanceUpperRight3 = { parent = "LanceUpperRight2", pivot = Vector3.new(4.8705, 9.1149, -21.0004), centre = Vector3.new(5.8843, 9.0689, -22.5144) },
		LanceUpperRight4 = { parent = "LanceUpperRight3", pivot = Vector3.new(6.7654, 9.0125, -24.0156), centre = Vector3.new(7.2425, 9.022, -25.5018) },
		LanceUpperRight5 = { parent = "LanceUpperRight4", pivot = Vector3.new(7.6035, 9.024, -26.9994), centre = Vector3.new(7.9178, 8.828, -28.4933) },
		LanceUpperRight6 = { parent = "LanceUpperRight5", pivot = Vector3.new(8.2659, 8.4928, -29.9967), centre = Vector3.new(8.7322, 7.8017, -31.9045) },
		LanceUpperRightClaw = { parent = "LanceUpperRight6", pivot = Vector3.new(9, 7.4, -33), centre = Vector3.new(9.1911, 6.2398, -33.9761) },
		Leg1Left = { parent = "Waist", pivot = Vector3.new(6.214, 1.2579, -3.2042), centre = Vector3.new(0.4826, 1.842, -1.7912) },
		Leg1LeftFoot = { parent = "Leg1LeftShin", pivot = Vector3.new(-14.7, -6.5, 2.5), centre = Vector3.new(-15.751, -9.6265, 1.6308) },
		Leg1LeftKnee = { parent = "Leg1Left", pivot = Vector3.new(-4.0155, 1.9589, -0.8547), centre = Vector3.new(-8.0199, 2.6819, 1.5907) },
		Leg1LeftShin = { parent = "Leg1LeftKnee", pivot = Vector3.new(-12, 3.5, 4), centre = Vector3.new(-13.4008, -1.8171, 3.1604) },
		Leg1Right = { parent = "Waist", pivot = Vector3.new(6.6497, 0.7636, -2.2223), centre = Vector3.new(7.0033, 0.8422, -2.1311) },
		Leg1RightFoot = { parent = "Leg1RightShin", pivot = Vector3.new(14.7, -6.5, 2.5), centre = Vector3.new(15.8513, -9.6895, 1.5882) },
		Leg1RightKnee = { parent = "Leg1Right", pivot = Vector3.new(7.9845, 0.6722, -1.6078), centre = Vector3.new(9.8483, 1.9726, 0.8884) },
		Leg1RightShin = { parent = "Leg1RightKnee", pivot = Vector3.new(12, 3.5, 4), centre = Vector3.new(13.4278, -1.8847, 3.1325) },
		Leg2Left = { parent = "Tail1", pivot = Vector3.new(4.7139, -5.0578, 11.8416), centre = Vector3.new(-0.5642, -4.0157, 11.626) },
		Leg2LeftFoot = { parent = "Leg2LeftShin", pivot = Vector3.new(-15.2, -6.5, 14.5), centre = Vector3.new(-16.2581, -9.6575, 14.6663) },
		Leg2LeftKnee = { parent = "Leg2Left", pivot = Vector3.new(-4.8669, -3.5767, 11.0294), centre = Vector3.new(-8.6656, -1.3175, 12.5457) },
		Leg2LeftShin = { parent = "Leg2LeftKnee", pivot = Vector3.new(-12.5, 1, 14), centre = Vector3.new(-13.9223, -3.0986, 14.2527) },
		Leg2Right = { parent = "Tail1", pivot = Vector3.new(5.7742, -4.8611, 10.0189), centre = Vector3.new(6.3622, -4.5124, 10.331) },
		Leg2RightFoot = { parent = "Leg2RightShin", pivot = Vector3.new(15.2, -6.5, 14.5), centre = Vector3.new(16.3746, -9.7805, 14.6943) },
		Leg2RightKnee = { parent = "Leg2Right", pivot = Vector3.new(7.6331, -3.9933, 10.869), centre = Vector3.new(9.8721, -1.7049, 12.3284) },
		Leg2RightShin = { parent = "Leg2RightKnee", pivot = Vector3.new(12.5, 1, 14), centre = Vector3.new(13.9522, -3.1743, 14.252) },
		Leg3Left = { parent = "Tail2", pivot = Vector3.new(-7.1783, -6.4698, 17.8681), centre = Vector3.new(-7.9215, -5.8959, 18.4711) },
		Leg3LeftFoot = { parent = "Leg3LeftShin", pivot = Vector3.new(-13.7, -6.5, 27.5), centre = Vector3.new(-14.8582, -9.7358, 28.7783) },
		Leg3LeftKnee = { parent = "Leg3Left", pivot = Vector3.new(-8.5366, -5.9605, 20.0583), centre = Vector3.new(-10.5979, -4.2058, 22.57) },
		Leg3LeftShin = { parent = "Leg3LeftKnee", pivot = Vector3.new(-12.5, -2.5, 25), centre = Vector3.new(-13.1663, -4.8092, 26.376) },
		Leg3Right = { parent = "Tail2", pivot = Vector3.new(-5.9102, -5.6252, 16.8043), centre = Vector3.new(-0.3932, -5.7988, 18.6827) },
		Leg3RightFoot = { parent = "Leg3RightShin", pivot = Vector3.new(13.7, -6.5, 27.5), centre = Vector3.new(14.7393, -9.6282, 28.6606) },
		Leg3RightKnee = { parent = "Leg3Right", pivot = Vector3.new(3.9634, -6.3723, 20.1426), centre = Vector3.new(8.3068, -4.4214, 22.6531) },
		Leg3RightShin = { parent = "Leg3RightKnee", pivot = Vector3.new(12.5, -2.5, 25), centre = Vector3.new(13.1523, -4.7913, 26.3896) },
		Light1 = { parent = "Eye1_4", pivot = Vector3.new(0.722, 5.6377, -18.3386), centre = Vector3.new(0.7378, 5.6166, -18.2303), light = 1, rise = Vector3.new(-0.0158, 0.0211, -0.108) },
		Light2 = { parent = "Eye2", pivot = Vector3.new(1.9103, 5.1013, -17.7129), centre = Vector3.new(1.8657, 5.0738, -17.6301), light = 2, rise = Vector3.new(0.0424, 0.0264, -0.0838) },
		Light3 = { parent = "Eye3", pivot = Vector3.new(0.1285, 4.2781, -19.0718), centre = Vector3.new(0.1367, 4.274, -18.9931), light = 3, rise = Vector3.new(-0.0106, 0.0031, -0.0782) },
		Light4 = { parent = "Eye4", pivot = Vector3.new(1.2856, 4.5376, -18.9116), centre = Vector3.new(1.2823, 4.5396, -18.8418), light = 4, rise = Vector3.new(0.0035, -0.002, -0.0695) },
		Light5 = { parent = "Eye5", pivot = Vector3.new(0.1223, 6.853, -18.2886), centre = Vector3.new(0.1319, 6.8309, -18.233), light = 5, rise = Vector3.new(-0.0115, 0.0214, -0.0553) },
		Light6 = { parent = "Eye6", pivot = Vector3.new(1.5579, 6.3655, -18.2024), centre = Vector3.new(1.5488, 6.3471, -18.1615), light = 6, rise = Vector3.new(0.009, 0.0183, -0.0408) },
		Light7 = { parent = "Eye7", pivot = Vector3.new(0.9275, 6.8395, -18.3213), centre = Vector3.new(0.9214, 6.8269, -18.2941), light = 7, rise = Vector3.new(0.0045, 0.013, -0.0272) },
		Light8 = { parent = "Eye8", pivot = Vector3.new(-0.578, 5.7592, -18.8915), centre = Vector3.new(-0.5659, 5.7469, -18.859), light = 8, rise = Vector3.new(-0.0121, 0.0123, -0.0324) },
		Mane1 = { parent = "Hood", pivot = Vector3.new(-0.0667, 9.7554, -19.1835), centre = Vector3.new(0.0897, 12.0417, -18.7184) },
		Mane10 = { parent = "Waist", pivot = Vector3.new(2.6771, 5.2689, -0.9471), centre = Vector3.new(2.9951, 5.5412, 0.8677) },
		Mane10Tip = { parent = "Mane10", pivot = Vector3.new(3.1297, 5.7625, 1.5424), centre = Vector3.new(3.181, 4.8296, 4.0572) },
		Mane1Tip = { parent = "Mane1", pivot = Vector3.new(0.1244, 12.7554, -18.6778), centre = Vector3.new(0.5104, 15.0802, -16.4139) },
		Mane2 = { parent = "Hood", pivot = Vector3.new(-0.5443, 10.7796, -17.4774), centre = Vector3.new(-0.7058, 12.7896, -16.7085) },
		Mane2Tip = { parent = "Mane2", pivot = Vector3.new(-0.7473, 13.5134, -16.5694), centre = Vector3.new(-1.1541, 15.2918, -13.5747) },
		Mane3 = { parent = "Hood", pivot = Vector3.new(-0.0248, 11.5447, -15.4665), centre = Vector3.new(0.1403, 13.3841, -14.2542) },
		Mane3Tip = { parent = "Mane3", pivot = Vector3.new(0.1782, 14.0647, -13.9612), centre = Vector3.new(0.6534, 15.0034, -10.7688) },
		Mane4 = { parent = "Hood", pivot = Vector3.new(-0.601, 11.992, -13.2393), centre = Vector3.new(-0.7366, 13.4428, -11.7545) },
		Mane4Tip = { parent = "Mane4", pivot = Vector3.new(-0.7793, 14.0721, -11.3252), centre = Vector3.new(-1.0023, 14.0003, -7.7296) },
		Mane5 = { parent = "Neck", pivot = Vector3.new(0.0483, 11.9864, -10.9501), centre = Vector3.new(0.2892, 13.0474, -9.1471) },
		Mane5Tip = { parent = "Mane5", pivot = Vector3.new(0.3415, 13.5599, -8.574), centre = Vector3.new(1.229, 12.6897, -5.3325) },
		Mane6 = { parent = "Neck", pivot = Vector3.new(-0.4312, 11.4618, -8.502), centre = Vector3.new(-0.3914, 11.9229, -6.3663) },
		Mane6Tip = { parent = "Mane6", pivot = Vector3.new(-0.3849, 12.2207, -5.6689), centre = Vector3.new(-0.1125, 10.3948, -2.7262) },
		Mane7 = { parent = "Neck", pivot = Vector3.new(0.5971, 10.3901, -6.2738), centre = Vector3.new(1.1012, 10.5709, -4.2189) },
		Mane7Tip = { parent = "Mane7", pivot = Vector3.new(1.2251, 10.7688, -3.4999), centre = Vector3.new(2.7813, 9.0541, -1.1749) },
		Mane8 = { parent = "Chest", pivot = Vector3.new(0.5029, 8.7822, -4.0663), centre = Vector3.new(0.9225, 8.3258, -1.7047) },
		Mane8Tip = { parent = "Mane8", pivot = Vector3.new(1.0072, 8.284, -0.9951), centre = Vector3.new(1.7795, 6.8525, 0.935) },
		Mane9 = { parent = "Chest", pivot = Vector3.new(2.1761, 7.0889, -2.4226), centre = Vector3.new(3.0684, 7.0269, -0.6667) },
		Mane9Tip = { parent = "Mane9", pivot = Vector3.new(3.3231, 7.0665, -0.011), centre = Vector3.new(4.9321, 6.1939, 1.851) },
		Neck = { parent = "Chest", pivot = Vector3.new(0.4588, 8.5413, -6.385), centre = Vector3.new(-0.0293, 10.4434, -8.9061) },
		Plate10A = { parent = "Trunk", pivot = Vector3.new(7.1014, 3.8556, -0.6771), centre = Vector3.new(9.0151, 0.5381, 3.0109), hinge = Vector3.new(-0.4821, 0.6278, 0.6111) },
		Plate10B = { parent = "Trunk", pivot = Vector3.new(5.4579, 4.934, 0.6968), centre = Vector3.new(6.7498, 3.2722, 4.1184), hinge = Vector3.new(-0.8819, 0.1498, 0.4471) },
		Plate10D = { parent = "Trunk", pivot = Vector3.new(2.4705, 4.3524, 1.4563), centre = Vector3.new(2.9136, 3.2335, 4.2854), hinge = Vector3.new(-0.8717, -0.49, -0.0025) },
		Plate10E = { parent = "Trunk", pivot = Vector3.new(0.8775, 2.6581, 0.8972), centre = Vector3.new(0.5883, 0.5716, 3.1023), hinge = Vector3.new(-0.4581, -0.8038, -0.3795) },
		Plate11A = { parent = "Waist", pivot = Vector3.new(4.9212, 6.5772, -1.8667), centre = Vector3.new(7.4825, 3.6295, -0.7082), hinge = Vector3.new(-0.6438, 0.1938, 0.7402) },
		Plate11C = { parent = "Waist", pivot = Vector3.new(0.6837, 4.8773, -0.5909), centre = Vector3.new(0.5691, 2.5719, 0.8778), hinge = Vector3.new(-0.6218, -0.6929, -0.365) },
		Plate12A = { parent = "Chest", pivot = Vector3.new(4.0319, 8.282, -4.2945), centre = Vector3.new(6.0975, 6.2177, -4.0497), hinge = Vector3.new(-0.4641, 0.3634, 0.8078) },
		Plate12B = { parent = "Chest", pivot = Vector3.new(2.6398, 8.6738, -2.7638), centre = Vector3.new(4.213, 7.0894, -1.0816), hinge = Vector3.new(-0.8425, -0.0843, 0.5321) },
		Plate12D = { parent = "Chest", pivot = Vector3.new(0.1092, 7.6935, -2.0195), centre = Vector3.new(1.0387, 5.9701, -0.3175), hinge = Vector3.new(-0.824, -0.5652, -0.04) },
		Plate12E = { parent = "Chest", pivot = Vector3.new(-1.2259, 6.2069, -2.7438), centre = Vector3.new(-0.7266, 3.4713, -1.668), hinge = Vector3.new(-0.4256, -0.7298, -0.5349) },
		Plate13A = { parent = "Chest", pivot = Vector3.new(2.5117, 10.2474, -5.5403), centre = Vector3.new(4.2622, 8.3396, -4.5562), hinge = Vector3.new(-0.7082, 0.4499, 0.5441) },
		Plate13C = { parent = "Chest", pivot = Vector3.new(-1.5676, 9.6296, -4.7885), centre = Vector3.new(-1.4205, 6.0106, -2.6803), hinge = Vector3.new(-0.6908, -0.6661, -0.2812) },
		Plate14A = { parent = "Chest", pivot = Vector3.new(2.5129, 11.0037, -8.4897), centre = Vector3.new(3.8997, 9.2146, -6.6468), hinge = Vector3.new(-0.5114, 0.7523, 0.4155) },
		Plate14B = { parent = "Chest", pivot = Vector3.new(1.1816, 12.0444, -7.8289), centre = Vector3.new(2.0388, 10.6422, -4.5031), hinge = Vector3.new(-0.9298, 0.262, 0.2584) },
		Plate14D = { parent = "Chest", pivot = Vector3.new(-1.2612, 11.8849, -7.5048), centre = Vector3.new(-0.9118, 10.2887, -4.1489), hinge = Vector3.new(-0.9234, -0.3836, -0.0119) },
		Plate14E = { parent = "Chest", pivot = Vector3.new(-2.5753, 10.664, -7.812), centre = Vector3.new(-2.7754, 8.0484, -5.0459), hinge = Vector3.new(-0.4977, -0.8216, -0.2778) },
		Plate15A = { parent = "Neck", pivot = Vector3.new(1.6152, 12.339, -10.8243), centre = Vector3.new(2.8001, 10.9036, -8.5874), hinge = Vector3.new(-0.7408, 0.6654, 0.0922) },
		Plate15C = { parent = "Neck", pivot = Vector3.new(-2.1432, 12.3206, -10.7094), centre = Vector3.new(-2.8331, 10.7398, -8.0794), hinge = Vector3.new(-0.7382, -0.6732, -0.0431) },
		Plate16A = { parent = "Neck", pivot = Vector3.new(2.0765, 11.7021, -13.5396), centre = Vector3.new(2.9612, 10.9062, -10.8123), hinge = Vector3.new(-0.5302, 0.8456, -0.0619) },
		Plate16B = { parent = "Neck", pivot = Vector3.new(0.8403, 12.7555, -13.6146), centre = Vector3.new(1.113, 13.0892, -10.8771), hinge = Vector3.new(-0.9481, 0.3176, -0.0145) },
		Plate16D = { parent = "Neck", pivot = Vector3.new(-1.4411, 12.7572, -13.5705), centre = Vector3.new(-1.5627, 13.0898, -10.4786), hinge = Vector3.new(-0.9473, -0.3163, 0.0516) },
		Plate16E = { parent = "Neck", pivot = Vector3.new(-2.6752, 11.7051, -13.4484), centre = Vector3.new(-3.3627, 11.0386, -10.8117), hinge = Vector3.new(-0.5285, -0.8452, 0.0799) },
		Plate17A = { parent = "Hood", pivot = Vector3.new(1.3386, 11.7837, -16.2434), centre = Vector3.new(2.3369, 11.4986, -13.7223), hinge = Vector3.new(-0.7624, 0.6096, -0.2173) },
		Plate17C = { parent = "Hood", pivot = Vector3.new(-1.9427, 11.7739, -16.2793), centre = Vector3.new(-2.9221, 11.6328, -13.4905), hinge = Vector3.new(-0.7633, -0.6139, 0.2012) },
		Plate18A = { parent = "Hood", pivot = Vector3.new(1.5882, 10.392, -18.3595), centre = Vector3.new(2.4807, 10.5767, -16.0215), hinge = Vector3.new(-0.5442, 0.7627, -0.3494) },
		Plate18B = { parent = "Hood", pivot = Vector3.new(0.6129, 11.0923, -18.6945), centre = Vector3.new(0.9096, 12.4663, -16.3468), hinge = Vector3.new(-0.9605, 0.2474, -0.1277) },
		Plate18D = { parent = "Hood", pivot = Vector3.new(-1.1677, 11.0881, -18.7054), centre = Vector3.new(-1.4976, 12.3475, -16.6167), hinge = Vector3.new(-0.9608, -0.2519, 0.116) },
		Plate18E = { parent = "Hood", pivot = Vector3.new(-2.1437, 10.3833, -18.3821), centre = Vector3.new(-3.0655, 10.7996, -15.8507), hinge = Vector3.new(-0.5449, -0.7651, 0.343) },
		Plate19A = { parent = "Hood", pivot = Vector3.new(0.681, 9.5963, -20.5044), centre = Vector3.new(1.799, 10.2362, -18.5338), hinge = Vector3.new(-0.8035, 0.3577, -0.4759) },
		Plate19C = { parent = "Hood", pivot = Vector3.new(-1.2036, 9.5892, -20.5178), centre = Vector3.new(-2.3702, 10.3099, -18.4869), hinge = Vector3.new(-0.8075, -0.3637, 0.4644) },
		Plate4A = { parent = "Tail3", pivot = Vector3.new(-2.8622, -4.209, 22.4042), centre = Vector3.new(-3.6394, -6.5814, 25.5711), hinge = Vector3.new(-0.4131, 0.8994, 0.1428) },
		Plate4B = { parent = "Tail3", pivot = Vector3.new(-4.1292, -2.4617, 22.4558), centre = Vector3.new(-5.3656, -4.3472, 26.2691), hinge = Vector3.new(-0.7909, 0.5912, -0.1577) },
		Plate4D = { parent = "Tail3", pivot = Vector3.new(-6.5614, -1.9982, 21.4454), centre = Vector3.new(-7.9916, -4.3014, 26.0791), hinge = Vector3.new(-0.8137, -0.2869, -0.5055) },
		Plate4E = { parent = "Tail3", pivot = Vector3.new(-7.9155, -3.2552, 20.3326), centre = Vector3.new(-9.5784, -6.102, 24.9654), hinge = Vector3.new(-0.4646, -0.7403, -0.486) },
		Plate5A = { parent = "Tail2", pivot = Vector3.new(-1.0325, -1.3257, 19.0019), centre = Vector3.new(-2.4551, -4.3239, 22.4081), hinge = Vector3.new(-0.5267, 0.8368, -0.1493) },
		Plate5C = { parent = "Tail2", pivot = Vector3.new(-5.1276, -0.5674, 16.5105), centre = Vector3.new(-8.0914, -3.119, 19.9926), hinge = Vector3.new(-0.5758, -0.6341, -0.5162) },
		Plate6A = { parent = "Tail2", pivot = Vector3.new(2.358, -1.4988, 16.0123), centre = Vector3.new(0.1609, -3.4859, 19.4544), hinge = Vector3.new(-0.3085, 0.9082, -0.2829) },
		Plate6B = { parent = "Tail2", pivot = Vector3.new(1.1893, 0.515, 14.9339), centre = Vector3.new(-1.6783, -0.3475, 19.232), hinge = Vector3.new(-0.626, 0.5185, -0.5825) },
		Plate6D = { parent = "Tail2", pivot = Vector3.new(-1.123, 0.7337, 12.7365), centre = Vector3.new(-4.3949, 0.3754, 16.8638), hinge = Vector3.new(-0.6585, -0.3969, -0.6394) },
		Plate6E = { parent = "Tail2", pivot = Vector3.new(-2.4426, -1.0402, 11.4412), centre = Vector3.new(-6.7377, -2.2178, 15.9), hinge = Vector3.new(-0.3835, -0.8416, -0.3804) },
		Plate7A = { parent = "Tail1", pivot = Vector3.new(5.1157, 0.2168, 11.6414), centre = Vector3.new(2.6817, -1.6327, 16.0554), hinge = Vector3.new(-0.5747, 0.7943, -0.1969) },
		Plate7C = { parent = "Tail1", pivot = Vector3.new(0.4642, 0.6963, 9.2593), centre = Vector3.new(-2.677, -1.0312, 11.2674), hinge = Vector3.new(-0.6106, -0.6699, -0.4223) },
		Plate8A = { parent = "Tail1", pivot = Vector3.new(7.6569, -0.0522, 7.2706), centre = Vector3.new(6.2832, -2.0665, 12.4614), hinge = Vector3.new(-0.4561, 0.8886, 0.0487) },
		Plate8B = { parent = "Tail1", pivot = Vector3.new(5.9561, 1.8775, 7.2049), centre = Vector3.new(4.1666, 1.3535, 11.86), hinge = Vector3.new(-0.8748, 0.4658, -0.1332) },
		Plate8D = { parent = "Tail1", pivot = Vector3.new(2.7539, 2.0871, 6.4036), centre = Vector3.new(0.9761, 1.6882, 10.1161), hinge = Vector3.new(-0.8838, -0.3497, -0.3109) },
		Plate8E = { parent = "Tail1", pivot = Vector3.new(1.0058, 0.3872, 5.5679), centre = Vector3.new(-1.0573, -0.9616, 8.4472), hinge = Vector3.new(-0.4783, -0.8231, -0.3062) },
		Plate9A = { parent = "Trunk", pivot = Vector3.new(7.3748, 2.5062, 3.3721), centre = Vector3.new(8.0124, -0.2134, 6.9696), hinge = Vector3.new(-0.6954, 0.6308, 0.3442) },
		Plate9C = { parent = "Trunk", pivot = Vector3.new(2.2056, 2.3248, 3.7194), centre = Vector3.new(0.718, 0.3437, 5.4013), hinge = Vector3.new(-0.6912, -0.6712, -0.268) },
		Root = { pivot = Vector3.new(-0, 0, 0), centre = Vector3.new(-0, 0, 0) },
		Tail1 = { parent = "Trunk", pivot = Vector3.new(3.1567, -1.7483, 9.2503), centre = Vector3.new(0.2926, -1.6349, 13.1498) },
		Tail2 = { parent = "Tail1", pivot = Vector3.new(-2.6182, -2.8547, 16.4646), centre = Vector3.new(-4.8686, -3.9246, 20.6562) },
		Tail3 = { parent = "Tail2", pivot = Vector3.new(-6.5288, -6.0666, 24.1402), centre = Vector3.new(-6.4514, -7.6539, 27.8705) },
		TailEnd = { parent = "Tail3", pivot = Vector3.new(-5.9821, -9.6288, 31.0648), centre = Vector3.new(-4.6637, -10.6469, 33.8899) },
		Trunk = { parent = "Root", pivot = Vector3.new(4.4404, -0.9467, 5.6818), centre = Vector3.new(4.0708, -0.152, 6.156) },
		Waist = { parent = "Trunk", pivot = Vector3.new(4.7905, 0.3031, 2.4472), centre = Vector3.new(3.9048, 2.6996, 0.2682) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number? } },
}
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureReach', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where the striking parts of the big creatures are, frame by frame, while they strike somebody straight ahead.
-- Dependencies: none. Made by tools/creatures/reach.py from the motion modules; do not edit.
-- Public: CreatureReach[kind][attack] = { hit = { from, to }, free, frames, near = { [studs to whom it strikes] = { [frame - hit[1] + 1] = lines } } };
-- a line is a row of x, y, z: studs from the spot on the ground under its middle, forward -Z.
return {
	Keeper = {
		Embrace = { hit = { 82, 96 }, free = 116, frames = 158, near = {
			[6] = {
				{ { -1.9, 4.1, -4.9, -2.8, 3.9, -5.9, -3.8, 3.8, -6.9, -4.9, 3.8, -7.6, -5.7, 4, -7.8, -6.2, 4.2, -7.9 }, { 1.9, 4, -4.9, 2.8, 3.8, -5.9, 3.8, 3.7, -6.9, 4.8, 3.8, -7.6, 5.6, 3.9, -7.8, 6.2, 4.1, -7.9 } },
				{ { -1.9, 4, -5, -2.7, 3.7, -6, -3.6, 3.5, -7.2, -4.5, 3.4, -8, -5.3, 3.5, -8.4, -5.8, 3.7, -8.5 }, { 1.8, 3.9, -5, 2.7, 3.7, -6.1, 3.6, 3.4, -7.2, 4.4, 3.4, -8, 5.2, 3.5, -8.4, 5.8, 3.6, -8.5 } },
				{ { -1.9, 3.9, -5.1, -2.6, 3.6, -6.2, -3.4, 3.3, -7.4, -4.2, 3.1, -8.4, -4.8, 3.1, -8.9, -5.4, 3.2, -9.1 }, { 1.8, 3.8, -5.1, 2.6, 3.5, -6.2, 3.4, 3.2, -7.4, 4.1, 3, -8.4, 4.8, 3, -8.9, 5.4, 3.1, -9.1 } },
				{ { -1.9, 3.8, -5.2, -2.6, 3.4, -6.3, -3.2, 3, -7.5, -3.9, 2.8, -8.6, -4.4, 2.7, -9.3, -4.9, 2.8, -9.6 }, { 1.8, 3.7, -5.2, 2.6, 3.4, -6.3, 3.2, 3, -7.6, 3.8, 2.7, -8.6, 4.4, 2.6, -9.3, 4.9, 2.7, -9.6 } },
				{ { -1.8, 3.7, -5.3, -2.5, 3.3, -6.4, -3.1, 2.8, -7.6, -3.6, 2.5, -8.8, -4, 2.4, -9.6, -4.4, 2.4, -9.9 }, { 1.8, 3.6, -5.3, 2.5, 3.2, -6.4, 3.1, 2.7, -7.7, 3.5, 2.4, -8.7, 4, 2.3, -9.5, 4.4, 2.3, -9.9 } },
				{ { -1.8, 3.6, -5.4, -2.5, 3.2, -6.5, -3, 2.7, -7.7, -3.4, 2.3, -8.9, -3.6, 2.1, -9.7, -3.9, 2, -10.2 }, { 1.8, 3.6, -5.4, 2.5, 3.1, -6.5, 3, 2.6, -7.8, 3.3, 2.2, -8.8, 3.6, 2, -9.7, 3.9, 1.9, -10.2 } },
				{ { -1.8, 3.6, -5.4, -2.5, 3.1, -6.5, -2.9, 2.5, -7.8, -3.1, 2.1, -9, -3.3, 1.8, -9.8, -3.5, 1.7, -10.3 }, { 1.8, 3.5, -5.4, 2.4, 3, -6.5, 2.9, 2.4, -7.8, 3.1, 2, -8.9, 3.3, 1.8, -9.7, 3.5, 1.7, -10.3 } },
				{ { -1.8, 3.5, -5.5, -2.4, 3, -6.5, -2.7, 2.4, -7.8, -2.9, 1.9, -9, -3, 1.6, -9.8, -3.1, 1.5, -10.4 }, { 1.8, 3.5, -5.5, 2.4, 2.9, -6.6, 2.7, 2.3, -7.8, 2.9, 1.8, -9, 3, 1.6, -9.8, 3.1, 1.4, -10.4 } },
				{ { -1.8, 3.5, -5.5, -2.4, 2.9, -6.6, -2.6, 2.3, -7.8, -2.7, 1.8, -9, -2.7, 1.5, -9.8, -2.7, 1.4, -10.4 }, { 1.8, 3.5, -5.5, 2.4, 2.8, -6.6, 2.6, 2.2, -7.9, 2.7, 1.7, -9, 2.7, 1.4, -9.8, 2.7, 1.3, -10.4 } },
				{ { -1.8, 3.5, -5.5, -2.4, 2.9, -6.5, -2.5, 2.2, -7.8, -2.5, 1.7, -9, -2.4, 1.4, -9.8, -2.4, 1.2, -10.3 }, { 1.8, 3.4, -5.5, 2.3, 2.8, -6.6, 2.5, 2.1, -7.8, 2.5, 1.6, -8.9, 2.4, 1.3, -9.7, 2.4, 1.2, -10.3 } },
				{ { -1.8, 3.5, -5.5, -2.3, 2.9, -6.5, -2.5, 2.2, -7.7, -2.3, 1.6, -8.9, -2.2, 1.3, -9.7, -2.1, 1.2, -10.3 }, { 1.8, 3.4, -5.5, 2.3, 2.8, -6.5, 2.5, 2.1, -7.8, 2.3, 1.5, -8.9, 2.2, 1.2, -9.7, 2.1, 1.1, -10.3 } },
				{ { -1.8, 3.5, -5.4, -2.3, 2.9, -6.5, -2.4, 2.1, -7.7, -2.2, 1.5, -8.8, -2, 1.2, -9.6, -1.9, 1.1, -10.1 }, { 1.8, 3.5, -5.4, 2.3, 2.8, -6.5, 2.4, 2, -7.7, 2.2, 1.5, -8.8, 2, 1.2, -9.6, 1.9, 1, -10.2 } },
				{ { -1.8, 3.5, -5.4, -2.3, 2.9, -6.4, -2.4, 2.1, -7.6, -2.1, 1.5, -8.7, -1.8, 1.2, -9.5, -1.7, 1, -10.0 }, { 1.8, 3.5, -5.4, 2.3, 2.8, -6.4, 2.4, 2, -7.7, 2.1, 1.4, -8.7, 1.9, 1.1, -9.5, 1.7, 1, -10.0 } },
				{ { -1.8, 3.6, -5.3, -2.3, 2.9, -6.3, -2.4, 2.1, -7.5, -2.1, 1.5, -8.6, -1.8, 1.2, -9.4, -1.6, 1, -9.9 }, { 1.8, 3.5, -5.3, 2.3, 2.8, -6.4, 2.4, 2, -7.6, 2.1, 1.4, -8.6, 1.8, 1.1, -9.3, 1.5, 1, -9.9 } },
				{ { -1.8, 3.6, -5.2, -2.3, 2.9, -6.3, -2.4, 2.1, -7.4, -2.1, 1.4, -8.5, -1.7, 1.1, -9.3, -1.5, 1, -9.8 }, { 1.8, 3.5, -5.2, 2.3, 2.8, -6.3, 2.4, 2, -7.5, 2.1, 1.4, -8.5, 1.7, 1.1, -9.2, 1.5, 0.9, -9.8 } },
			},
		} },
		Lash = { hit = { 64, 76 }, free = 88, frames = 128, near = {
			[6] = {
				{ { 1.2, 3.5, -5.4, 1.1, 3, -6.7, 0.7, 2.7, -8.1, 0.4, 2.8, -9.2, 0.3, 3.3, -9.9, 0.3, 3.8, -10.2 } },
				{ { 1.2, 3.3, -5.5, 1.1, 2.8, -6.7, 0.7, 2.2, -8, 0.4, 2, -9.2, 0.2, 2.3, -10, 0.1, 2.8, -10.4 } },
				{ { 1.2, 3.2, -5.5, 1.1, 2.5, -6.7, 0.7, 1.9, -8, 0.3, 1.5, -9, 0.1, 1.5, -9.9, 0, 1.8, -10.4 } },
				{ { 1.2, 3.1, -5.5, 1.1, 2.4, -6.7, 0.7, 1.6, -7.9, 0.3, 1.1, -8.9, 0.1, 0.9, -9.7, -0, 1.1, -10.3 } },
				{ { 1.2, 3.1, -5.6, 1.1, 2.3, -6.7, 0.7, 1.5, -7.8, 0.3, 0.9, -8.8, -0, 0.6, -9.6, -0.1, 0.6, -10.2 } },
				{ { 1.2, 3.1, -5.6, 1.1, 2.2, -6.6, 0.7, 1.4, -7.8, 0.2, 0.9, -8.7, -0.1, 0.6, -9.5, -0.2, 0.5, -10.1 } },
				{ { 1.2, 3.1, -5.5, 1.2, 2.2, -6.6, 0.7, 1.4, -7.7, 0.2, 0.9, -8.7, -0.2, 0.6, -9.4, -0.4, 0.5, -10.0 } },
				{ { 1.2, 3.1, -5.5, 1.2, 2.3, -6.6, 0.8, 1.4, -7.7, 0.1, 0.9, -8.5, -0.3, 0.6, -9.2, -0.5, 0.5, -9.8 } },
				{ { 1.3, 3.2, -5.4, 1.3, 2.3, -6.5, 0.8, 1.4, -7.6, 0.1, 0.9, -8.4, -0.4, 0.6, -9, -0.6, 0.5, -9.6 } },
				{ { 1.3, 3.2, -5.4, 1.3, 2.4, -6.4, 0.8, 1.5, -7.5, 0.1, 0.9, -8.3, -0.5, 0.6, -8.8, -0.8, 0.5, -9.3 } },
				{ { 1.3, 3.3, -5.3, 1.4, 2.4, -6.3, 0.9, 1.5, -7.4, 0.2, 0.9, -8.1, -0.5, 0.6, -8.6, -0.9, 0.5, -9.1 } },
				{ { 1.4, 3.3, -5.2, 1.5, 2.5, -6.2, 1, 1.6, -7.3, 0.3, 1, -8, -0.4, 0.6, -8.4, -0.9, 0.5, -8.8 } },
				{ { 1.4, 3.4, -5, 1.5, 2.5, -6.1, 1.1, 1.6, -7.2, 0.4, 1, -7.9, -0.3, 0.6, -8.3, -0.8, 0.5, -8.6 } },
			},
		} },
		Sweep = { hit = { 66, 82 }, free = 94, frames = 134, near = {
			[6] = {
				{ { -1.4, 3.9, -3.9, -1.9, 3.5, -5.1, -2.8, 3, -6.1, -4, 2.7, -6.6, -4.8, 2.5, -6.7, -5.4, 2.5, -6.8 } },
				{ { -1.3, 3.9, -4.1, -1.6, 3.4, -5.3, -2.2, 3, -6.6, -3.2, 2.6, -7.4, -4, 2.4, -7.6, -4.6, 2.4, -7.7 } },
				{ { -1.2, 3.8, -4.3, -1.4, 3.4, -5.5, -1.7, 2.9, -6.9, -2.4, 2.5, -7.9, -3.1, 2.3, -8.3, -3.7, 2.2, -8.5 } },
				{ { -1.1, 3.8, -4.5, -1.2, 3.3, -5.7, -1.3, 2.8, -7.1, -1.7, 2.4, -8.3, -2.2, 2.2, -8.9, -2.8, 2.1, -9.1 } },
				{ { -1, 3.8, -4.6, -1, 3.3, -5.9, -0.9, 2.7, -7.2, -1, 2.4, -8.5, -1.4, 2.1, -9.2, -1.9, 2, -9.5 } },
				{ { -1, 3.7, -4.7, -0.8, 3.2, -6, -0.5, 2.7, -7.3, -0.5, 2.3, -8.5, -0.7, 2.1, -9.3, -1, 1.9, -9.8 } },
				{ { -0.9, 3.7, -4.8, -0.6, 3.2, -6, -0.2, 2.6, -7.3, 0, 2.2, -8.5, 0, 2, -9.3, -0.2, 1.9, -9.8 } },
				{ { -0.9, 3.7, -4.9, -0.5, 3.2, -6, 0.1, 2.6, -7.2, 0.5, 2.2, -8.4, 0.6, 2, -9.2, 0.5, 1.8, -9.8 } },
				{ { -0.9, 3.7, -4.9, -0.5, 3.1, -6, 0.3, 2.6, -7.1, 0.9, 2.2, -8.2, 1.2, 1.9, -9, 1.2, 1.8, -9.5 } },
				{ { -0.9, 3.7, -4.9, -0.4, 3.1, -6, 0.4, 2.6, -7, 1.2, 2.2, -7.9, 1.6, 1.9, -8.7, 1.7, 1.8, -9.2 } },
				{ { -0.9, 3.7, -4.8, -0.5, 3.1, -6, 0.4, 2.5, -6.9, 1.4, 2.2, -7.7, 2, 2, -8.4, 2.2, 1.9, -8.9 } },
				{ { -0.9, 3.7, -4.8, -0.5, 3.1, -5.9, 0.4, 2.5, -6.9, 1.5, 2.2, -7.5, 2.2, 2, -8, 2.5, 1.9, -8.5 } },
				{ { -0.9, 3.7, -4.7, -0.6, 3.1, -5.9, 0.4, 2.5, -6.8, 1.5, 2.1, -7.4, 2.2, 2, -7.7, 2.7, 1.9, -8.1 } },
				{ { -1, 3.8, -4.7, -0.6, 3.1, -5.8, 0.3, 2.5, -6.7, 1.4, 2.1, -7.3, 2.2, 2, -7.6, 2.7, 2, -7.8 } },
				{ { -1, 3.8, -4.6, -0.7, 3.1, -5.7, 0.2, 2.5, -6.7, 1.3, 2.1, -7.2, 2.1, 2, -7.4, 2.7, 2, -7.6 } },
				{ { -1.1, 3.8, -4.5, -0.8, 3.1, -5.6, 0, 2.5, -6.6, 1.1, 2, -7.2, 2, 1.9, -7.4, 2.5, 2, -7.4 } },
				{ { -1.1, 3.8, -4.4, -0.9, 3.1, -5.5, -0.1, 2.4, -6.5, 1, 2, -7.1, 1.8, 1.9, -7.3, 2.4, 1.9, -7.3 } },
			},
		} },
	},
	Stooper = {
		Reap = { hit = { 66, 84 }, free = 98, frames = 146, near = {
			[9] = {
				{ { -2.8, 12.6, 3.5, -3.9, 11.3, 0.6, -4.4, 10.2, -0.9, -4.7, 9.4, -2, -4.9, 9.1, -2.5, -5.4, 4.8, -6, -5.6, 5.4, -6.0 } },
				{ { -2.7, 12.3, 3.3, -3.7, 10.7, 0.5, -4, 9.7, -1, -4.3, 8.8, -2, -4.4, 8.4, -2.6, -4.5, 3.9, -5.7, -4.8, 4.5, -5.8 } },
				{ { -2.6, 12, 3.3, -3.4, 10.2, 0.5, -3.7, 9.1, -1, -3.8, 8.2, -2, -3.9, 7.8, -2.6, -3.7, 3.1, -5.4, -3.9, 3.7, -5.5 } },
				{ { -2.5, 11.7, 3.2, -3.1, 9.8, 0.5, -3.3, 8.6, -1, -3.3, 7.7, -2, -3.4, 7.3, -2.6, -2.9, 2.4, -5.1, -3.1, 3, -5.3 } },
				{ { -2.4, 11.4, 3.1, -2.9, 9.4, 0.5, -2.9, 8.2, -1, -2.9, 7.3, -2, -2.9, 6.8, -2.5, -2.1, 1.9, -4.9, -2.4, 2.5, -5.0 } },
				{ { -2.3, 11.2, 3, -2.6, 9, 0.5, -2.5, 7.8, -0.9, -2.4, 6.9, -2, -2.4, 6.5, -2.5, -1.4, 1.5, -4.6, -1.6, 2.1, -4.8 } },
				{ { -2.2, 11.1, 2.9, -2.4, 8.7, 0.5, -2.2, 7.5, -0.9, -2, 6.7, -1.9, -1.9, 6.2, -2.4, -0.7, 1.2, -4.5, -1, 1.8, -4.7 } },
				{ { -2.1, 11, 2.9, -2.2, 8.5, 0.6, -2, 7.3, -0.8, -1.7, 6.5, -1.9, -1.5, 6, -2.4, -0.1, 1.1, -4.4, -0.4, 1.7, -4.7 } },
				{ { -2.1, 10.9, 2.8, -2.1, 8.4, 0.5, -1.8, 7.2, -0.8, -1.4, 6.4, -1.8, -1.2, 5.9, -2.4, 0.5, 1.1, -4.4, 0.2, 1.7, -4.7 } },
				{ { -2, 10.9, 2.7, -2, 8.3, 0.5, -1.6, 7.1, -0.9, -1.2, 6.3, -1.9, -1, 5.9, -2.4, 1, 1.2, -4.5, 0.7, 1.7, -4.7 } },
				{ { -2, 10.8, 2.6, -2, 8.3, 0.4, -1.5, 7.1, -0.9, -1.1, 6.3, -1.9, -0.8, 5.9, -2.4, 1.4, 1.3, -4.6, 1.2, 1.9, -4.8 } },
				{ { -2, 10.8, 2.6, -2, 8.3, 0.3, -1.5, 7.1, -1, -1, 6.3, -2, -0.7, 5.9, -2.5, 1.8, 1.5, -4.7, 1.6, 2.1, -4.9 } },
				{ { -1.9, 10.8, 2.5, -1.9, 8.3, 0.3, -1.5, 7.1, -1.1, -0.9, 6.3, -2.1, -0.6, 6, -2.6, 2.1, 1.7, -4.9, 1.9, 2.3, -5.1 } },
				{ { -1.9, 10.8, 2.5, -1.9, 8.3, 0.2, -1.4, 7.1, -1.2, -0.9, 6.4, -2.2, -0.5, 6, -2.7, 2.3, 1.9, -5.1, 2.1, 2.6, -5.2 } },
				{ { -1.9, 10.8, 2.4, -1.9, 8.3, 0.1, -1.4, 7.1, -1.2, -0.8, 6.4, -2.2, -0.5, 6.1, -2.7, 2.5, 2.2, -5.2, 2.3, 2.8, -5.4 } },
				{ { -1.9, 10.8, 2.4, -1.9, 8.4, 0.1, -1.4, 7.2, -1.3, -0.8, 6.5, -2.3, -0.4, 6.2, -2.8, 2.6, 2.4, -5.4, 2.4, 3, -5.5 } },
				{ { -1.9, 10.8, 2.4, -1.9, 8.4, 0, -1.4, 7.3, -1.3, -0.8, 6.6, -2.4, -0.4, 6.3, -2.9, 2.6, 2.6, -5.6, 2.5, 3.2, -5.7 } },
				{ { -1.9, 10.8, 2.4, -1.9, 8.5, 0, -1.4, 7.3, -1.4, -0.8, 6.7, -2.4, -0.4, 6.4, -2.9, 2.6, 2.8, -5.7, 2.5, 3.4, -5.8 } },
				{ { -1.9, 10.9, 2.4, -1.9, 8.6, -0, -1.4, 7.4, -1.4, -0.8, 6.8, -2.5, -0.4, 6.6, -3, 2.7, 3, -5.9, 2.6, 3.6, -5.9 } },
			},
		} },
		Sweep = { hit = { 82, 100 }, free = 112, frames = 172, near = {
			[9] = {
				{ { 4, 11.4, 3.5, 7.6, 7.8, 0.5, 10.4, 5.8, -1, 12.5, 5, -1.7, 13.8, 4.9, -1.8, 17.1, 6, -1.7, 16.4, 5.5, -1.7 } },
				{ { 3.8, 11.3, 3.3, 7.1, 7.6, 0.1, 9.6, 5.4, -1.5, 11.7, 4.5, -2.4, 12.9, 4.3, -2.7, 16.2, 5.3, -2.9, 15.5, 4.8, -2.9 } },
				{ { 3.7, 11.2, 3.2, 6.5, 7.5, -0.4, 8.8, 5.2, -2.2, 10.7, 4.1, -3.2, 11.8, 3.8, -3.6, 15.1, 4.7, -4.2, 14.5, 4.3, -4.1 } },
				{ { 3.5, 11.2, 3, 5.8, 7.3, -0.9, 7.8, 5, -2.9, 9.6, 3.8, -4, 10.7, 3.5, -4.5, 13.9, 4.3, -5.5, 13.3, 3.9, -5.4 } },
				{ { 3.4, 11.1, 2.9, 5.1, 7.3, -1.3, 6.8, 4.8, -3.5, 8.4, 3.6, -4.8, 9.4, 3.2, -5.4, 12.5, 3.9, -6.7, 11.9, 3.5, -6.5 } },
				{ { 3.3, 11.1, 2.7, 4.5, 7.3, -1.6, 5.6, 4.7, -4, 7.1, 3.5, -5.4, 8, 3, -6.1, 11, 3.7, -7.8, 10.4, 3.3, -7.5 } },
				{ { 3.2, 11, 2.6, 4, 7.3, -1.9, 4.6, 4.7, -4.5, 5.7, 3.3, -6, 6.6, 2.9, -6.8, 9.4, 3.5, -8.8, 8.8, 3.1, -8.4 } },
				{ { 3.2, 11, 2.6, 3.6, 7.3, -2, 3.7, 4.7, -4.7, 4.4, 3.3, -6.5, 5.2, 2.8, -7.3, 7.8, 3.4, -9.5, 7.3, 3, -9.1 } },
				{ { 3.2, 11, 2.5, 3.5, 7.3, -2.1, 3.1, 4.8, -4.8, 3.2, 3.4, -6.7, 3.9, 2.8, -7.7, 6.4, 3.3, -10, 5.8, 3, -9.6 } },
				{ { 3.2, 10.9, 2.5, 3.5, 7.3, -2.2, 2.8, 4.9, -4.9, 2.4, 3.5, -6.8, 2.7, 2.9, -7.9, 5.1, 3.3, -10.3, 4.6, 3, -9.9 } },
				{ { 3.2, 10.9, 2.4, 3.4, 7.3, -2.2, 2.7, 4.9, -5, 1.9, 3.6, -6.8, 1.8, 3, -7.9, 3.9, 3.3, -10.6, 3.3, 3, -10.1 } },
				{ { 3.2, 10.9, 2.4, 3.4, 7.3, -2.3, 2.7, 5, -5, 1.6, 3.7, -6.8, 1.1, 3.2, -7.8, 2.6, 3.2, -10.9, 2.1, 3, -10.3 } },
				{ { 3.2, 10.9, 2.4, 3.4, 7.3, -2.3, 2.6, 5, -5.1, 1.5, 3.8, -6.8, 0.8, 3.3, -7.7, 1.2, 3.1, -11.1, 0.8, 3.1, -10.4 } },
				{ { 3.2, 11, 2.4, 3.4, 7.4, -2.3, 2.6, 5.1, -5.1, 1.5, 3.9, -6.8, 0.6, 3.5, -7.7, -0.1, 3.1, -11, -0.2, 3.1, -10.2 } },
				{ { 3.2, 11, 2.4, 3.4, 7.4, -2.4, 2.6, 5.1, -5.1, 1.4, 4, -6.9, 0.6, 3.6, -7.7, -0.9, 3.2, -10.8, -0.9, 3.3, -10.0 } },
				{ { 3.2, 11, 2.4, 3.4, 7.5, -2.4, 2.6, 5.2, -5.2, 1.4, 4.1, -6.9, 0.5, 3.7, -7.7, -1.4, 3.4, -10.6, -1.2, 3.5, -9.8 } },
				{ { 3.2, 11.1, 2.4, 3.4, 7.5, -2.4, 2.6, 5.3, -5.2, 1.4, 4.2, -6.9, 0.5, 3.8, -7.7, -1.5, 3.5, -10.5, -1.3, 3.6, -9.7 } },
				{ { 3.2, 11.1, 2.4, 3.4, 7.6, -2.3, 2.6, 5.4, -5.2, 1.4, 4.3, -6.9, 0.5, 3.9, -7.7, -1.6, 3.6, -10.5, -1.4, 3.7, -9.7 } },
				{ { 3.2, 11.1, 2.5, 3.4, 7.6, -2.3, 2.6, 5.4, -5.2, 1.4, 4.3, -6.9, 0.5, 4, -7.7, -1.7, 3.8, -10.4, -1.4, 3.9, -9.7 } },
			},
		} },
	},
	ElderMind = {
		Lance = { hit = { 79, 87 }, free = 134, frames = 134, near = {
			[22] = {
				{ { -0.8, 8.6, -21.5, -0.3, 3.9, -21.8, -0.9, 9, -22.3, 1.2, 6.1, -22.2 } },
				{ { -1, 8.6, -21.1, -0.5, 3.9, -21.6, -1.1, 8.8, -23.1, 0.6, 6.4, -21.0 } },
				{ { -1.1, 8.6, -20.8, -0.6, 3.9, -21.4, -1.3, 8.3, -24, -0.1, 6.9, -21.0 } },
				{ { -1.3, 8.7, -20.6, -0.8, 4, -21.1, -1.5, 7.8, -24.5, -0.4, 7.2, -21.2 } },
				{ { -1.5, 8.8, -20.6, -1, 4.1, -21, -1.6, 7.7, -24.6, -0.6, 7.4, -21.3 } },
				{ { -1.6, 9, -20.6, -1.1, 4.2, -21, -1.8, 7.6, -24.8, -0.7, 7.7, -21.4 } },
				{ { -1.7, 9.1, -20.7, -1.2, 4.4, -21, -1.8, 7.6, -24.9, -0.9, 7.9, -21.6 } },
				{ { -1.7, 9.3, -20.8, -1.2, 4.5, -21, -1.9, 7.4, -25.2, -1, 8, -21.8 } },
				{ { -1.7, 9.4, -21, -1.2, 4.6, -21, -1.8, 7.2, -25.4, -1, 8.1, -22.1 } },
			},
			[28] = {
				{ { -1.1, 10.3, -25.6, -0.7, 5.9, -27.4, -0.3, 1.3, -29.8, 0.2, 4.8, -30.0 } },
				{ { -1.2, 10.1, -25.3, -0.8, 5.8, -27.2, -0.5, 1.7, -30.3, -0.1, 5.2, -30.0 } },
				{ { -1.4, 10.1, -25, -0.9, 5.7, -26.9, -0.6, 2.2, -30.6, -0.4, 5.6, -29.8 } },
				{ { -1.5, 10.2, -24.9, -1, 5.7, -26.7, -0.8, 2.5, -30.7, -0.7, 5.9, -29.5 } },
				{ { -1.5, 10.3, -24.9, -1, 5.8, -26.6, -0.9, 2.6, -30.6, -2.4, 5.3, -29.0 } },
				{ { -1.5, 10.4, -24.9, -1.1, 5.9, -26.6, -0.9, 2.6, -30.6, -0, 5.7, -29.1 } },
				{ { -1.5, 10.5, -25, -1, 6, -26.6, -0.8, 2.6, -30.5, -0.2, 5.8, -29.1 } },
				{ { -1.5, 10.6, -25.1, -1, 6, -26.7, -0.8, 2.5, -30.3, -0.2, 5.8, -29.2 } },
				{ { -1.4, 10.7, -25.3, -1, 6.1, -26.7, -0.7, 2.3, -30.1, -0.3, 5.7, -29.2 } },
			},
			[34] = {
				{ { -1.2, 12.4, -28.5, -0.8, 8.6, -31.3, -0.4, 4.6, -34.5, -0.4, 8.1, -34.3 } },
				{ { -1.3, 12.2, -28.2, -0.9, 8.4, -31.1, -0.5, 4.6, -34.5, -0.9, 8.1, -34.4 } },
				{ { -1.3, 12.1, -28, -0.9, 8.2, -30.8, -0.6, 4.6, -34.4, -1.2, 8, -34.8 } },
				{ { -1.4, 12.1, -28, -1, 8.1, -30.7, -0.6, 4.5, -34.3, -1.4, 7.9, -35.1 } },
				{ { -1.4, 12.1, -27.9, -1, 8.2, -30.6, -0.7, 4.5, -34.2, -1.5, 7.8, -35.4 } },
				{ { -1.4, 12.2, -27.9, -1, 8.2, -30.6, -0.7, 4.6, -34.2, -1.5, 7.7, -35.6 } },
				{ { -1.4, 12.3, -28, -1, 8.3, -30.6, -0.7, 4.6, -34.1, -1.5, 7.6, -35.7 } },
				{ { -1.4, 12.4, -28.1, -1, 8.4, -30.6, -0.6, 4.6, -34.1, -1.5, 7.5, -35.9 } },
				{ { -1.3, 12.6, -28.2, -0.9, 8.5, -30.7, -0.6, 4.6, -34.1, -1.5, 7.4, -36.0 } },
			},
		} },
		Stamp = { hit = { 100, 106 }, free = 176, frames = 176, near = {
			[22] = {
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
			},
			[28] = {
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
			},
			[34] = {
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
				{ { -11.4, 3.7, -24.7, -9.6, -0, -25.3 }, { 11.4, 3.7, -24.7, 9.8, -0.2, -25.1 } },
			},
		} },
		Volley = { hit = { 92, 146 }, free = 200, frames = 200, near = {
			[22] = {
				{ { -1.1, 9.6, -20.5, -0.7, 5, -21.7, -0.4, 0.6, -24.4, 0.1, 4.1, -24.4 }, { 5.1, 31.7, -15.4, 5.3, 33.9, -15.6, 5.7, 35.8, -17.5, 7, 36.1, -19.9 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.3, 38.9, -17.9, -6.9, 39.4, -20.4 }, { 1.1, 34.5, -13.1, 1.3, 37.6, -13.5, 1.7, 39.9, -15.8, 2.1, 38.8, -18.6 } },
				{ { -1.2, 9.5, -20.1, -0.8, 4.9, -21.5, -0.7, 2.1, -25.8, -0.4, 5.4, -24.5 }, { 5.1, 31.5, -16.6, 5.3, 33.7, -17, 5.7, 35.6, -18.8, 7.1, 35.8, -21.2 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.2, 39, -17.9, -6.6, 39.7, -20.5 }, { 1.2, 34.5, -13.2, 1.4, 37.6, -13.6, 1.8, 39.9, -15.8, 2.3, 39, -18.7 } },
				{ { -1.3, 9.5, -19.8, -0.9, 5, -21.2, -1, 3.2, -26, -0.6, 6.1, -24.0 }, { 4.8, 31, -18.7, 5, 33.1, -19.2, 5.4, 34.9, -21.1, 6.6, 34.6, -23.6 }, { -4.3, 32.7, -14.7, -4.6, 36.1, -15.2, -5.2, 38.9, -17.9, -6.8, 39.4, -20.5 }, { 1.1, 34.5, -13.2, 1.3, 37.5, -13.6, 1.7, 39.9, -15.9, 2.1, 38.8, -18.7 } },
				{ { -1.4, 9.6, -19.7, -1, 5, -21, -1.1, 3.7, -26, -0.8, 6.3, -23.6 }, { 4.5, 29.6, -21.4, 4.7, 31.6, -22.2, 5.1, 33.3, -24.3, 6.1, 32.8, -26.8 }, { -4.4, 32.7, -14.8, -4.6, 36.1, -15.2, -5.2, 39, -17.8, -6.8, 39.8, -20.3 }, { 1.1, 34.4, -13.3, 1.3, 37.5, -13.7, 1.7, 39.9, -15.9, 2.1, 39.1, -18.8 } },
				{ { -1.5, 9.6, -19.7, -1, 5, -21, -1.2, 3.9, -26, -0.6, 6.2, -23.4 }, { 4.2, 26.9, -24.1, 4.4, 28.6, -25.5, 4.8, 29.9, -27.8, 5.6, 28.9, -30.2 }, { -4.3, 32.7, -14.8, -4.6, 36.1, -15.3, -5.1, 38.9, -18, -6.5, 39.6, -20.6 }, { 1.1, 34.4, -13.4, 1.3, 37.5, -13.8, 1.7, 39.9, -16, 2.2, 38.9, -18.9 } },
				{ { -1.5, 9.7, -19.8, -1.1, 5.1, -21, -1.3, 3.9, -26, -0.8, 6.2, -23.3 }, { 3.8, 22.9, -25.9, 4, 24, -27.8, 4.3, 24.7, -30.4, 4.9, 23.3, -32.7 }, { -4.3, 32.7, -14.8, -4.5, 36.1, -15.2, -5.1, 39, -17.8, -6.7, 39.9, -20.2 }, { 1.1, 34.4, -13.5, 1.3, 37.5, -13.8, 1.6, 40, -15.9, 2, 39.1, -18.9 } },
				{ { -1.5, 9.8, -19.9, -1.1, 5.1, -21, -1.3, 3.9, -26, -0.8, 6.2, -23.3 }, { 3.5, 18.5, -26.1, 3.6, 18.6, -28.3, 3.8, 18.3, -31, 4.2, 16.3, -32.7 }, { -4.3, 32.7, -14.9, -4.5, 36, -15.4, -5.1, 38.9, -18.1, -6.6, 39.6, -20.6 }, { 1.1, 34.4, -13.6, 1.3, 37.5, -13.9, 1.7, 39.9, -16.1, 2.1, 39, -19.0 } },
				{ { -1.6, 9.8, -20, -1.1, 5.2, -21, -1.3, 3.8, -26, -0.9, 6.2, -23.4 }, { 3.1, 14.8, -24.8, 3.1, 13.9, -26.9, 3.1, 12.6, -29.2, 3.4, 10, -30.2 }, { -4.2, 32.6, -15, -4.4, 36, -15.4, -5, 39, -17.9, -6.4, 39.9, -20.5 }, { 1.1, 34.3, -13.7, 1.2, 37.4, -14, 1.6, 39.9, -16.1, 2.1, 39.1, -19.0 } },
				{ { -1.6, 9.9, -20.2, -1.1, 5.2, -21, -1.3, 3.6, -25.9, -0.9, 6.1, -23.5 }, { 2.7, 12.5, -23.1, 2.6, 10.9, -24.7, 2.5, 8.8, -26.4, 2.6, 6, -26.3 }, { -4.3, 32.6, -15.2, -4.6, 36, -15.7, -5.2, 38.8, -18.3, -6.8, 39.6, -20.8 }, { 1.1, 34.3, -13.9, 1.2, 37.4, -14.2, 1.6, 39.8, -16.4, 1.9, 39, -19.3 } },
				{ { -1.6, 9.9, -20.5, -1.1, 5.2, -21.1, -1.3, 3.2, -25.8, -0.9, 5.9, -23.6 }, { 2.5, 11.3, -21.7, 2.2, 9.4, -22.9, 1.9, 7, -24, 1.9, 4.4, -23.1 }, { -4.2, 32.5, -15.3, -4.4, 36, -15.7, -4.9, 38.9, -18.2, -6.4, 39.8, -20.8 }, { 1, 34.2, -14, 1.1, 37.3, -14.2, 1.5, 39.8, -16.3, 2, 39, -19.2 } },
				{ { -1.5, 10, -20.8, -1.1, 5.3, -21.2, -1.1, 2.3, -25.4, -0.8, 5.5, -23.8 }, { 2.3, 10.9, -20.9, 1.9, 8.8, -21.7, 1.5, 6.3, -22.5, 1.5, 3.9, -21.2 }, { -4.3, 32.5, -15.6, -4.6, 35.9, -16, -5.1, 38.8, -18.6, -6.6, 39.7, -21.1 }, { 1, 34.2, -14.2, 1.2, 37.3, -14.4, 1.5, 39.8, -16.6, 1.9, 39.1, -19.5 } },
				{ { -1.5, 10.2, -21.2, -1, 5.4, -21.4, -0.9, 1.2, -24.3, -0.9, 4.7, -23.9 }, { 2.3, 10.7, -20.5, 1.8, 8.6, -21, 1.3, 6, -21.7, 1.2, 3.5, -20.4 }, { -4.2, 32.5, -15.6, -4.4, 35.9, -16, -5, 38.8, -18.5, -6.6, 39.6, -21.0 }, { 0.9, 34.1, -14.3, 1, 37.3, -14.5, 1.4, 39.8, -16.6, 1.7, 39, -19.5 } },
				{ { -1.4, 10.3, -21.7, -1, 5.6, -21.6, -0.6, 0.5, -22.4, -1.2, 3.8, -23.5 }, { 2.3, 10.6, -20.5, 1.8, 8.4, -20.8, 1.2, 5.9, -21.3, 1.1, 3.3, -20.2 }, { -4.3, 32.5, -15.9, -4.5, 35.9, -16.3, -5, 38.8, -18.8, -6.4, 39.8, -21.3 }, { 1, 34.1, -14.4, 1.1, 37.2, -14.7, 1.5, 39.8, -16.7, 2, 39.1, -19.6 } },
				{ { -1.3, 10.5, -22.3, -0.9, 5.8, -22, -0.4, 0.8, -20.7, -1.2, 3.4, -23.0 }, { 2.3, 10.4, -20.4, 1.8, 8.2, -20.7, 1.2, 5.7, -21.1, 1, 3.1, -20.1 }, { -4.2, 32.4, -16, -4.5, 35.8, -16.4, -5.1, 38.7, -18.9, -6.6, 39.5, -21.5 }, { 0.9, 34.1, -14.5, 1, 37.2, -14.7, 1.3, 39.7, -16.8, 1.7, 38.9, -19.7 } },
				{ { -1.2, 10.8, -23, -0.8, 6, -22.5, -0.3, 1.5, -20.1, -1.3, 3.5, -22.8 }, { 2.3, 10.2, -20.2, 1.8, 8, -20.5, 1.2, 5.4, -21, 1, 2.8, -20.0 }, { -4.3, 32.4, -16.3, -4.6, 35.8, -16.7, -5.1, 38.7, -19.2, -6.7, 39.6, -21.7 }, { 0.9, 34.1, -14.6, 1, 37.2, -14.8, 1.3, 39.8, -16.8, 1.8, 39.2, -19.8 } },
				{ { -1, 11.1, -23.8, -0.7, 6.4, -23.2, -0.2, 2.1, -20.3, -1.3, 3.9, -23.2 }, { 2.3, 10, -19.8, 1.8, 7.8, -20.2, 1.2, 5.3, -20.8, 0.9, 2.7, -20.1 }, { -4.2, 32.3, -16.9, -4.5, 35.7, -17.4, -5, 38.5, -20.1, -6.5, 39.1, -22.7 }, { 0.8, 34, -14.7, 0.9, 37.1, -14.9, 1.3, 39.7, -16.9, 1.9, 38.9, -19.8 } },
				{ { -0.8, 11.5, -24.7, -0.6, 6.8, -24.1, -0.2, 2.6, -21.1, -1.1, 4.7, -23.8 }, { 2.3, 9.9, -19.5, 1.8, 7.8, -19.9, 1.3, 5.3, -20.6, 1, 2.5, -20.2 }, { -4.1, 32.1, -18.3, -4.4, 35.5, -18.8, -5.1, 38.3, -21.5, -6.6, 38.7, -24.1 }, { 0.8, 34, -14.8, 0.9, 37.1, -14.9, 1.2, 39.7, -16.9, 1.7, 39.3, -19.9 } },
				{ { -0.7, 12.2, -25.7, -0.5, 7.4, -25.2, -0.2, 3.2, -22.3, -0.9, 6.4, -23.5 }, { 2.4, 9.9, -19.2, 1.9, 7.7, -19.6, 1.3, 5.2, -20.4, 1.1, 2.5, -20.3 }, { -3.9, 31.5, -20.7, -4.2, 34.9, -21.5, -4.8, 37.5, -24.4, -6.1, 37.3, -27.1 }, { 0.7, 34, -14.9, 0.8, 37.1, -15, 1.2, 39.6, -17.1, 1.8, 39, -20.0 } },
				{ { -0.7, 13, -26.9, -0.5, 8.2, -26.7, -0.3, 3.8, -24, -0.6, 7, -22.6 }, { 2.5, 9.9, -19, 2, 7.7, -19.4, 1.4, 5.2, -20.2, 1.2, 2.5, -20.3 }, { -3.5, 30, -23.9, -3.8, 33.2, -25.2, -4.4, 35.6, -28.2, -5.5, 35.1, -31.0 }, { 0.7, 34, -14.9, 0.7, 37.1, -15, 1.1, 39.7, -16.9, 1.8, 39.3, -19.9 } },
				{ { -0.7, 14.2, -28.1, -0.6, 9.4, -28.4, -0.4, 4.8, -26.2, -0.6, 5.1, -22.6 }, { 2.6, 9.9, -18.9, 2.1, 7.8, -19.2, 1.5, 5.3, -20, 1.3, 2.5, -20.3 }, { -3.1, 26.9, -27.2, -3.4, 29.6, -29.4, -4, 31.4, -32.8, -4.9, 30.3, -35.5 }, { 0.6, 34, -15, 0.7, 37.1, -15.2, 1, 39.6, -17.2, 1.6, 39.1, -20.2 } },
				{ { -0.7, 15.6, -29.3, -0.7, 10.9, -30.2, -0.6, 6, -28.6, -0.8, 5.4, -25.1 }, { 2.7, 10, -18.9, 2.2, 7.8, -19.1, 1.6, 5.3, -19.9, 1.4, 2.6, -20.1 }, { -2.6, 22.3, -29.4, -2.8, 23.9, -32.4, -3.3, 24.8, -36.2, -3.9, 23.2, -38.7 }, { 0.5, 33.9, -15.1, 0.6, 37, -15.1, 1, 39.7, -17, 1.8, 39.3, -19.9 } },
				{ { -0.8, 17.3, -30.3, -0.9, 12.7, -32, -0.8, 7.7, -31.2, -1.1, 6.3, -28.0 }, { 2.8, 10, -18.9, 2.3, 7.9, -19.1, 1.7, 5.3, -19.8, 1.5, 2.6, -20.0 }, { -2.1, 17.1, -29.6, -2.2, 17.1, -33, -2.6, 16.4, -36.8, -3.1, 14.1, -38.7 }, { 0.5, 33.9, -15.2, 0.6, 37, -15.3, 0.9, 39.6, -17.3, 1.7, 39.2, -20.2 } },
				{ { -0.9, 19.2, -31.3, -1, 15, -33.7, -1, 9.9, -33.8, -1.3, 7.8, -31.0 }, { 2.8, 10, -18.9, 2.3, 7.8, -19.1, 1.7, 5.3, -19.7, 1.5, 2.5, -19.9 }, { -1.6, 13, -27.9, -1.6, 11.2, -30.8, -1.8, 8.8, -33.9, -2.3, 5.8, -34.6 }, { 0.4, 33.9, -15.3, 0.4, 37, -15.3, 0.8, 39.6, -17.2, 1.5, 39.3, -20.2 } },
				{ { -0.9, 21.3, -31.9, -1.1, 17.7, -35.1, -1.2, 12.8, -36.3, -1.5, 10.1, -34.0 }, { 2.8, 10, -19, 2.3, 7.8, -19.2, 1.7, 5.2, -19.6, 1.4, 2.5, -19.7 }, { -1.3, 10.5, -25.6, -1.1, 7.6, -27.5, -1, 3.9, -28.9, -1.1, 6, -31.1 }, { 0.4, 33.8, -15.4, 0.5, 37, -15.6, 0.9, 39.6, -17.5, 1.8, 39.3, -20.4 } },
				{ { -1, 23.6, -32.2, -1.2, 20.8, -36, -1.4, 16.3, -38.4, -1.7, 13.1, -36.8 }, { 2.8, 10, -19.3, 2.3, 7.8, -19.3, 1.7, 5.2, -19.6, 1.4, 2.5, -19.5 }, { -1, 9.4, -23.8, -0.6, 6.1, -24.8, -0.3, 2.2, -24.5, 1.1, 4.5, -26.0 }, { 0.3, 33.8, -15.5, 0.4, 36.9, -15.6, 0.6, 39.5, -17.5, 1.4, 39.1, -20.4 } },
				{ { -1.1, 26.1, -32, -1.4, 24.3, -36.4, -1.5, 20.4, -39.9, -1.9, 17, -39.3 }, { 2.9, 10, -19.5, 2.3, 7.8, -19.5, 1.7, 5.3, -19.7, 1.4, 2.5, -19.2 }, { -0.9, 9, -22.7, -0.4, 5.6, -23.3, 0.3, 1.9, -22.2, 1.1, 3.9, -24.3 }, { 0.3, 33.8, -15.7, 0.4, 36.9, -15.8, 0.7, 39.5, -17.7, 1.5, 39.3, -20.7 } },
				{ { -1.3, 28.5, -31.4, -1.6, 27.9, -36.2, -1.7, 25.3, -40.6, -2.1, 21.8, -41.2 }, { 2.9, 10.1, -19.9, 2.4, 8, -19.8, 1.8, 5.4, -19.8, 1.5, 2.7, -18.9 }, { -0.9, 8.9, -22.2, -0.2, 5.5, -22.5, 0.6, 1.8, -21.8, 0.7, 3.7, -24.1 }, { 0.3, 33.7, -15.8, 0.3, 36.8, -15.8, 0.7, 39.4, -17.7, 1.5, 39, -20.6 } },
				{ { -1.5, 30.8, -30.3, -1.8, 31.6, -35, -2, 30.7, -40.1, -2.3, 27.8, -42.0 }, { 3, 10.3, -20.3, 2.5, 8.1, -20.2, 1.8, 5.5, -20, 1.6, 3.1, -18.7 }, { -0.9, 8.8, -22.1, -0.1, 5.4, -22.1, 0.7, 1.6, -22, 0.7, 4, -23.8 }, { 0.3, 33.7, -16, 0.3, 36.8, -16, 0.6, 39.5, -17.9, 1.3, 39.3, -20.8 } },
				{ { -2, 32.9, -28.7, -2.3, 35.2, -32.9, -2.4, 36.3, -37.9, -2.7, 34.5, -41.0 }, { 3.1, 10.5, -20.9, 2.6, 8.4, -20.7, 1.9, 5.8, -20.3, 1.7, 3.6, -18.6 }, { -0.8, 8.6, -22, -0.1, 5.3, -22, 0.8, 1.5, -22.1, 1.3, 4.2, -23.2 }, { 0.2, 33.6, -16, 0.3, 36.7, -16.1, 0.7, 39.3, -18.1, 1.4, 38.9, -21.0 } },
				{ { -2.6, 34.6, -26.7, -3, 38.3, -29.7, -3, 41.3, -33.9, -3.3, 41.3, -37.4 }, { 3.2, 10.8, -21.5, 2.6, 8.7, -21.3, 2, 6.1, -20.7, 1.9, 4.2, -18.7 }, { -0.8, 8.5, -21.8, -0, 5.1, -22, 0.8, 1.3, -22.2, 1.8, 4.1, -21.8 }, { 0.3, 33.6, -16.3, 0.3, 36.7, -16.4, 0.7, 39.4, -18.3, 1.4, 39.1, -21.2 } },
				{ { -3.5, 35.7, -24.2, -3.8, 40.3, -25.7, -3.8, 44.9, -28.1, -4.2, 46.6, -31.1 }, { 3.2, 11.2, -22.3, 2.7, 9, -22, 2.1, 6.5, -21.3, 2.1, 4.8, -19.1 }, { -0.7, 8.3, -21.5, -0, 5, -21.9, 0.7, 1.3, -23, 1.4, 4.3, -23.4 }, { 0.2, 33.5, -17, 0.3, 36.6, -17.2, 0.6, 39.1, -19.2, 1.2, 38.5, -22.2 } },
				{ { -4.7, 36.1, -21.6, -4.9, 40.8, -21.2, -4.7, 46, -21.3, -5.3, 49, -23.0 }, { 3.2, 11.7, -23.2, 2.7, 9.5, -22.9, 2.1, 7, -22.1, 2.3, 5.4, -19.9 }, { -0.7, 8.3, -21.2, 0, 5, -21.7, 0.5, 1.8, -24, 0.3, 4.9, -23.9 }, { 0.2, 33.3, -18.4, 0.3, 36.4, -18.6, 0.7, 39, -20.6, 1.2, 38.4, -23.5 } },
				{ { -5.9, 35.5, -19, -6.2, 39.8, -16.9, -5.8, 44.6, -14.9, -6.7, 48, -14.8 }, { 3.1, 12.2, -24.1, 2.7, 10, -24, 2.2, 7.5, -23.1, 2.5, 6, -20.9 }, { -0.7, 8.3, -21, 0, 5, -21.5, 0.2, 2.4, -24.5, -0.1, 5.3, -23.7 }, { 0.3, 32.9, -20.8, 0.4, 35.9, -21.3, 0.8, 38.4, -23.5, 1, 37.5, -26.4 } },
				{ { -7.2, 34.4, -16.9, -7.5, 37.7, -13.5, -7, 41.3, -9.9, -8.1, 44.2, -8.2 }, { 3.1, 12.9, -25.1, 2.7, 10.6, -25.1, 2.2, 8.1, -24.4, 2.6, 6.5, -22.2 }, { -0.8, 8.3, -20.9, -0, 4.9, -21.4, 0.1, 2.7, -24.6, -0.3, 5.5, -23.4 }, { 0.3, 31.5, -24, 0.4, 34.5, -24.9, 0.8, 36.8, -27.3, 0.8, 35.8, -30.1 } },
				{ { -8.4, 32.8, -15.4, -8.7, 35, -11.1, -8.2, 37.4, -6.6, -9.4, 39.2, -3.8 }, { 3.1, 13.7, -26.2, 2.8, 11.4, -26.4, 2.3, 8.9, -25.8, 2.8, 7.1, -23.7 }, { -0.8, 8.3, -20.9, -0.1, 4.9, -21.3, 0, 2.7, -24.6, 0.4, 5.4, -23.2 }, { 0.4, 28.7, -27.5, 0.6, 31.3, -29.2, 1, 33.1, -31.9, 0.9, 31.8, -34.7 } },
				{ { -9.4, 31.2, -14.4, -9.7, 32.4, -9.8, -9.2, 33.7, -4.8, -10.3, 34.3, -1.5 }, { 3.1, 14.6, -27.2, 2.8, 12.4, -27.7, 2.5, 9.8, -27.3, 3.1, 7.9, -25.4 }, { -0.9, 8.3, -20.9, -0.1, 4.9, -21.3, -0, 2.7, -24.5, -0.2, 5.4, -23.1 }, { 0.5, 24.3, -29.9, 0.7, 26, -32.5, 1, 27, -35.6, 0.8, 25.3, -38.1 } },
				{ { -10.3, 29.7, -13.9, -10.6, 30.2, -9.1, -10.1, 30.8, -4, -10.9, 30.4, -0.6 }, { 3.2, 15.7, -28.1, 3, 13.6, -28.9, 2.7, 11, -28.8, 3.4, 8.9, -27.2 }, { -1, 8.3, -20.9, -0.2, 5, -21.2, -0.1, 2.6, -24.4, -0.3, 5.4, -23.0 }, { 0.8, 19.3, -30.2, 0.9, 19.5, -33.3, 1.2, 19.2, -36.5, 1, 16.9, -38.5 } },
				{ { -10.9, 28.6, -13.7, -11.3, 28.6, -8.9, -10.7, 28.7, -3.8, -11.3, 27.8, -0.4 }, { 3.3, 17, -28.9, 3.2, 15.1, -30, 3, 12.4, -30.3, 3.7, 10.2, -29.0 }, { -1.1, 8.3, -21, -0.3, 5, -21.2, -0.1, 2.5, -24.2, -0.3, 5.3, -23.0 }, { 1, 15.2, -28.5, 1.1, 13.8, -31.3, 1.3, 12, -34.1, 1, 9.1, -34.9 } },
				{ { -11.3, 27.8, -13.6, -11.7, 27.5, -8.8, -11.2, 27.4, -3.7, -11.6, 26.2, -0.4 }, { 3.5, 18.5, -29.5, 3.4, 16.8, -30.9, 3.3, 14.2, -31.6, 4, 11.8, -30.6 }, { -1.1, 8.3, -21.1, -0.3, 5, -21.2, -0.1, 2.3, -24.1, -0.4, 5.1, -23.1 }, { 1.3, 12.8, -26.3, 1.2, 10.4, -28.1, 1.3, 7.5, -29.8, 0.9, 4.5, -29.3 } },
				{ { -11.6, 27.3, -13.6, -12, 26.8, -8.9, -11.5, 26.6, -3.8, -11.8, 25.2, -0.5 }, { 3.7, 20.1, -29.8, 3.7, 18.7, -31.5, 3.6, 16.2, -32.6, 4.4, 13.7, -32.0 }, { -1.2, 8.3, -21.3, -0.4, 5, -21.3, -0, 2, -23.7, -0.6, 4.9, -23.1 }, { 1.4, 11.8, -24.4, 1.3, 8.9, -25.4, 1.2, 5.7, -26.1, 0.7, 3.4, -24.1 } },
				{ { -11.7, 27.1, -13.7, -12.2, 26.5, -8.9, -11.7, 26.1, -3.8, -12, 24.7, -0.6 }, { 3.9, 21.6, -29.8, 4, 20.5, -31.7, 3.9, 18.3, -33.2, 4.8, 15.7, -33.0 }, { -1.2, 8.4, -21.6, -0.4, 5.1, -21.4, 0.1, 1.6, -23.2, -0.8, 4.5, -23.1 }, { 1.5, 11.5, -23.2, 1.3, 8.5, -23.7, 1, 5.2, -23.8, 0.6, 4.2, -21.0 } },
				{ { -11.8, 26.9, -13.7, -12.3, 26.3, -9, -11.9, 26, -3.9, -12.1, 24.5, -0.7 }, { 4.2, 22.9, -29.5, 4.2, 22.1, -31.6, 4.2, 20.1, -33.4, 5.1, 17.5, -33.7 }, { -1.3, 8.5, -21.9, -0.4, 5.2, -21.5, 0.3, 1.4, -22.4, -1.1, 4.1, -22.9 }, { 1.6, 11.5, -22.6, 1.3, 8.4, -22.7, 1, 5.1, -22.7, 1, 7.9, -21.4 } },
				{ { -11.9, 26.9, -13.8, -12.4, 26.2, -9, -12, 25.9, -3.9, -12.2, 24.5, -0.7 }, { 4.4, 23.8, -29.2, 4.5, 23.2, -31.4, 4.4, 21.4, -33.4, 5.4, 18.9, -34.2 }, { -1.3, 8.6, -22.3, -0.5, 5.3, -21.8, 0.5, 1.5, -21.5, -1.3, 3.8, -22.5 }, { 1.6, 11.4, -22.5, 1.3, 8.3, -22.3, 1, 5.1, -22.2, 1, 7.9, -21.1 } },
				{ { -11.9, 26.8, -13.8, -12.5, 26.2, -9.1, -12, 25.9, -4, -12.2, 24.4, -0.8 }, { 4.6, 24, -29.1, 4.7, 23.5, -31.3, 4.6, 22, -33.5, 5.6, 19.6, -34.6 }, { -1.4, 8.8, -22.8, -0.5, 5.5, -22.1, 0.5, 2, -20.9, -1.5, 3.9, -22.2 }, { 1.7, 11.3, -22.4, 1.4, 8.2, -22.2, 1, 5, -22, 1.8, 7.6, -23.3 } },
				{ { -11.9, 26.8, -13.9, -12.5, 26.2, -9.1, -12.1, 25.9, -4, -12.3, 24.4, -0.8 }, { 4.7, 23.5, -29.3, 4.8, 23, -31.5, 4.7, 21.7, -33.8, 5.7, 19.5, -35.2 }, { -1.5, 9, -23.4, -0.6, 5.8, -22.6, 0.5, 2.5, -20.7, -1.6, 4.2, -22.1 }, { 1.8, 11.2, -22.2, 1.5, 8.1, -22.1, 1.1, 4.8, -22, 1.1, 7.5, -20.6 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.2, 25.8, -4.1, -12.4, 24.4, -0.8 }, { 4.8, 22.3, -29.6, 4.8, 21.7, -31.8, 4.7, 20.5, -34.2, 5.6, 18.4, -35.7 }, { -1.5, 9.3, -24, -0.7, 6, -23.2, 0.3, 3, -21, -1.7, 4.7, -22.4 }, { 2, 11.1, -21.8, 1.6, 8, -21.8, 1.3, 4.8, -22, 0, 7.6, -22.1 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.3, 25.8, -4.1, -12.5, 24.4, -0.9 }, { 4.9, 20.3, -29.8, 4.9, 19.6, -31.9, 4.7, 18.5, -34.4, 5.5, 16.5, -36.1 }, { -1.7, 9.6, -24.8, -0.9, 6.4, -24, 0.1, 3.4, -21.6, -1.7, 5.6, -22.7 }, { 2.1, 11.2, -21.4, 1.7, 8.1, -21.5, 1.3, 4.8, -22, 1, 7.6, -23.3 } },
				{ { -12.1, 26.7, -13.9, -12.7, 26.1, -9.2, -12.4, 25.8, -4.1, -12.6, 24.4, -0.9 }, { 5, 17.8, -29.5, 4.9, 16.9, -31.6, 4.6, 16, -34, 5.2, 14, -35.9 }, { -1.8, 10.1, -25.7, -1.1, 6.8, -24.9, -0.2, 3.8, -22.6, -1.2, 6.5, -21.5 }, { 2.1, 11.2, -21.2, 1.7, 8.1, -21.3, 1.4, 4.9, -22, 1.4, 7.6, -23.5 } },
				{ { -12.1, 26.6, -14, -12.8, 26, -9.2, -12.4, 25.7, -4.1, -12.7, 24.4, -0.9 }, { 5.1, 15.3, -28.5, 4.9, 14.2, -30.5, 4.6, 13.4, -33, 5, 11.5, -35.0 }, { -2, 10.8, -26.6, -1.4, 7.4, -26.1, -0.6, 4.3, -24, -1.3, 6.2, -21.7 }, { 2.1, 11.3, -21.1, 1.7, 8.2, -21.1, 1.4, 5, -21.8, 1.5, 7.4, -23.8 } },
				{ { -12.2, 26.6, -14, -12.8, 26, -9.3, -12.5, 25.7, -4.1, -12.8, 24.3, -0.9 }, { 5.2, 13, -26.9, 5, 11.8, -28.8, 4.6, 11.1, -31.3, 4.8, 9.3, -33.5 }, { -2.3, 11.7, -27.6, -1.7, 8.3, -27.5, -1, 4.9, -25.6, -1.5, 4.5, -22.6 }, { 2.1, 11.3, -21.1, 1.7, 8.2, -21, 1.4, 5, -21.7, 1.6, 7.2, -23.9 } },
				{ { -12.2, 26.6, -14, -12.9, 26, -9.3, -12.6, 25.7, -4.1, -12.9, 24.3, -0.9 }, { 5.3, 11.1, -24.9, 5, 9.8, -26.8, 4.6, 9.3, -29.3, 4.5, 7.7, -31.6 }, { -2.6, 12.8, -28.6, -2.1, 9.4, -28.9, -1.5, 5.8, -27.5, -2.1, 4.7, -24.7 }, { 2.1, 11.4, -21.1, 1.7, 8.3, -21, 1.4, 5.1, -21.7, 1.6, 7.1, -24.0 } },
				{ { -12.3, 26.5, -14, -12.9, 25.9, -9.3, -12.7, 25.6, -4.1, -13, 24.3, -0.9 }, { 5.3, 9.7, -22.9, 5, 8.4, -24.8, 4.5, 7.9, -27.3, 4.2, 6.5, -29.7 }, { -2.9, 14.1, -29.5, -2.5, 10.8, -30.4, -2, 7, -29.6, -2.7, 5.4, -27.1 }, { 2, 11.4, -21.1, 1.6, 8.3, -21, 1.3, 5.1, -21.7, 1.6, 7, -24.1 } },
				{ { -12.3, 26.5, -14, -13, 25.9, -9.3, -12.7, 25.6, -4.1, -13.1, 24.2, -0.9 }, { 5.1, 8.6, -21.3, 4.8, 7.3, -23.2, 4.3, 7, -25.8, 3.7, 5.8, -28.2 }, { -3.2, 15.6, -30.3, -3, 12.5, -31.7, -2.6, 8.6, -31.6, -3.3, 6.6, -29.5 }, { 2, 11.5, -21.2, 1.6, 8.4, -21.1, 1.3, 5.2, -21.6, 1.6, 6.9, -24.1 } },
				{ { -12.3, 26.5, -14, -13, 25.8, -9.3, -12.8, 25.5, -4.1, -13.1, 24.2, -0.9 }, { 4.8, 7.9, -20.3, 4.4, 6.7, -22.2, 4, 6.4, -24.8, 3.3, 5.3, -27.3 }, { -3.5, 17.4, -30.8, -3.4, 14.6, -32.8, -3.1, 10.7, -33.4, -3.9, 8.3, -31.8 }, { 1.9, 11.5, -21.4, 1.5, 8.4, -21.2, 1.2, 5.2, -21.6, 1.5, 6.7, -24.2 } },
				{ { -12.4, 26.4, -14, -13.1, 25.8, -9.3, -12.9, 25.5, -4.1, -13.2, 24.1, -0.9 }, { 4.5, 7.4, -19.8, 4.2, 6.2, -21.7, 3.7, 6.1, -24.3, 3, 5.1, -26.8 }, { -3.9, 19.2, -31, -3.8, 16.9, -33.6, -3.6, 13.2, -34.9, -4.5, 10.5, -33.8 }, { 1.8, 11.6, -21.6, 1.5, 8.5, -21.3, 1.2, 5.2, -21.6, 1.5, 6.5, -24.4 } },
			},
			[28] = {
				{ { -1.1, 11.6, -23.8, -0.8, 7.6, -26.3, -0.4, 3.3, -29.2, -0.1, 6.8, -29.1 }, { 5.2, 31.7, -15.3, 5.3, 33.9, -15.6, 5.7, 35.8, -17.4, 7, 36.2, -19.9 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.3, 38.9, -17.9, -6.9, 39.4, -20.4 }, { 1.1, 34.5, -13.1, 1.3, 37.6, -13.5, 1.7, 39.9, -15.8, 2.1, 38.8, -18.6 } },
				{ { -1.2, 11.5, -23.5, -0.8, 7.4, -26, -0.5, 3.4, -29.3, -0.4, 7, -29.0 }, { 5.1, 31.6, -16.5, 5.3, 33.8, -16.8, 5.7, 35.7, -18.7, 7.1, 35.9, -21.0 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.2, 39, -17.9, -6.6, 39.7, -20.5 }, { 1.2, 34.5, -13.2, 1.4, 37.6, -13.6, 1.8, 39.9, -15.8, 2.3, 39, -18.7 } },
				{ { -1.3, 11.4, -23.3, -0.9, 7.3, -25.8, -0.6, 3.5, -29.3, -0.7, 7.1, -28.9 }, { 4.8, 31.1, -18.4, 5, 33.3, -18.9, 5.4, 35.1, -20.8, 6.6, 34.8, -23.3 }, { -4.3, 32.7, -14.7, -4.6, 36.1, -15.2, -5.2, 38.9, -17.9, -6.8, 39.4, -20.5 }, { 1.1, 34.5, -13.2, 1.3, 37.5, -13.6, 1.7, 39.9, -15.9, 2.1, 38.8, -18.7 } },
				{ { -1.3, 11.4, -23.2, -0.9, 7.2, -25.6, -0.6, 3.6, -29.2, -1, 7, -28.7 }, { 4.5, 30, -20.9, 4.7, 32.1, -21.7, 5.1, 33.8, -23.8, 6.2, 33.3, -26.3 }, { -4.4, 32.7, -14.8, -4.6, 36.1, -15.2, -5.2, 39, -17.8, -6.8, 39.8, -20.3 }, { 1.1, 34.4, -13.3, 1.3, 37.5, -13.7, 1.7, 39.9, -15.9, 2.1, 39.1, -18.8 } },
				{ { -1.3, 11.4, -23.3, -0.9, 7.2, -25.6, -0.6, 3.5, -29.2, -1.3, 7, -28.6 }, { 4.2, 27.8, -23.6, 4.4, 29.7, -24.9, 4.8, 31, -27.2, 5.7, 30, -29.6 }, { -4.3, 32.7, -14.8, -4.6, 36.1, -15.3, -5.1, 38.9, -18, -6.5, 39.6, -20.6 }, { 1.1, 34.4, -13.4, 1.3, 37.5, -13.8, 1.7, 39.9, -16, 2.2, 38.9, -18.9 } },
				{ { -1.3, 11.4, -23.3, -0.9, 7.2, -25.6, -0.6, 3.5, -29.2, -1.5, 6.9, -28.5 }, { 3.9, 24.5, -25.6, 4, 25.8, -27.4, 4.3, 26.7, -30, 5, 25.3, -32.3 }, { -4.3, 32.7, -14.8, -4.5, 36.1, -15.2, -5.1, 39, -17.8, -6.7, 39.9, -20.2 }, { 1.1, 34.4, -13.5, 1.3, 37.5, -13.8, 1.6, 40, -15.9, 2, 39.1, -18.9 } },
				{ { -1.4, 11.5, -23.4, -0.9, 7.2, -25.7, -0.6, 3.5, -29.1, -1.6, 6.8, -28.5 }, { 3.6, 20.8, -26.4, 3.6, 21.2, -28.6, 3.9, 21.2, -31.3, 4.4, 19.3, -33.2 }, { -4.3, 32.7, -14.9, -4.5, 36, -15.4, -5.1, 38.9, -18.1, -6.6, 39.6, -20.6 }, { 1.1, 34.4, -13.6, 1.3, 37.5, -13.9, 1.7, 39.9, -16.1, 2.1, 39, -19.0 } },
				{ { -1.4, 11.5, -23.6, -1, 7.3, -25.7, -0.7, 3.4, -29.1, -1.7, 6.7, -28.5 }, { 3.3, 17.4, -26, 3.3, 17, -28.2, 3.4, 16.1, -30.7, 3.8, 13.7, -32.1 }, { -4.2, 32.6, -15, -4.4, 36, -15.4, -5, 39, -17.9, -6.4, 39.9, -20.5 }, { 1.1, 34.3, -13.7, 1.2, 37.4, -14, 1.6, 39.9, -16.1, 2.1, 39.1, -19.0 } },
				{ { -1.4, 11.6, -23.8, -1, 7.3, -25.9, -0.7, 3.3, -29.1, -1.7, 6.6, -28.6 }, { 3.1, 14.9, -25, 2.9, 13.8, -27, 2.9, 12.3, -29.2, 3.1, 9.6, -29.9 }, { -4.3, 32.6, -15.2, -4.6, 36, -15.7, -5.2, 38.8, -18.3, -6.8, 39.6, -20.8 }, { 1.1, 34.3, -13.9, 1.2, 37.4, -14.2, 1.6, 39.8, -16.4, 1.9, 39, -19.3 } },
				{ { -1.4, 11.7, -24, -1, 7.3, -26, -0.7, 3.2, -29, -1.8, 6.5, -28.7 }, { 2.9, 13.5, -24.1, 2.6, 12, -25.8, 2.4, 10.1, -27.6, 2.6, 7.4, -27.9 }, { -4.2, 32.5, -15.3, -4.4, 36, -15.7, -4.9, 38.9, -18.2, -6.4, 39.8, -20.8 }, { 1, 34.2, -14, 1.1, 37.3, -14.2, 1.5, 39.8, -16.3, 2, 39, -19.2 } },
				{ { -1.4, 11.8, -24.3, -1, 7.4, -26.2, -0.6, 3.1, -28.9, -1.7, 6.4, -28.8 }, { 2.8, 12.8, -23.5, 2.5, 11.1, -24.9, 2.1, 9, -26.6, 2.2, 6.3, -26.7 }, { -4.3, 32.5, -15.6, -4.6, 35.9, -16, -5.1, 38.8, -18.6, -6.6, 39.7, -21.1 }, { 1, 34.2, -14.2, 1.2, 37.3, -14.4, 1.5, 39.8, -16.6, 1.9, 39.1, -19.5 } },
				{ { -1.3, 12, -24.7, -0.9, 7.5, -26.4, -0.6, 3, -28.7, -1.6, 6.4, -28.9 }, { 2.7, 12.6, -23.3, 2.4, 10.7, -24.5, 1.9, 8.5, -26, 2, 5.8, -26.1 }, { -4.2, 32.5, -15.6, -4.4, 35.9, -16, -5, 38.8, -18.5, -6.6, 39.6, -21.0 }, { 0.9, 34.1, -14.3, 1, 37.3, -14.5, 1.4, 39.8, -16.6, 1.7, 39, -19.5 } },
				{ { -1.2, 12.2, -25.2, -0.9, 7.7, -26.7, -0.5, 2.9, -28.5, -1.4, 6.3, -29.1 }, { 2.7, 12.5, -23.3, 2.3, 10.5, -24.4, 1.8, 8.3, -25.7, 1.9, 5.5, -25.8 }, { -4.3, 32.5, -15.9, -4.5, 35.9, -16.3, -5, 38.8, -18.8, -6.4, 39.8, -21.3 }, { 1, 34.1, -14.4, 1.1, 37.2, -14.7, 1.5, 39.8, -16.7, 2, 39.1, -19.6 } },
				{ { -1.2, 12.5, -25.7, -0.8, 8, -27.1, -0.4, 3, -28.3, -2.4, 5.7, -27.2 }, { 2.7, 12.3, -23.3, 2.3, 10.3, -24.3, 1.8, 8, -25.6, 1.8, 5.3, -25.7 }, { -4.2, 32.4, -16, -4.5, 35.8, -16.4, -5.1, 38.7, -18.9, -6.6, 39.5, -21.5 }, { 0.9, 34.1, -14.5, 1, 37.2, -14.7, 1.3, 39.7, -16.8, 1.7, 38.9, -19.7 } },
				{ { -1, 12.9, -26.2, -0.7, 8.3, -27.6, -0.3, 3.2, -28.2, -1.5, 6.4, -29.2 }, { 2.7, 12, -23.2, 2.3, 10.1, -24.2, 1.8, 7.8, -25.5, 1.8, 5.1, -25.6 }, { -4.3, 32.4, -16.3, -4.6, 35.8, -16.7, -5.1, 38.7, -19.2, -6.7, 39.6, -21.7 }, { 0.9, 34.1, -14.6, 1, 37.2, -14.8, 1.3, 39.8, -16.8, 1.8, 39.2, -19.8 } },
				{ { -0.9, 13.3, -26.9, -0.7, 8.7, -28.1, -0.3, 3.6, -28.3, -1.2, 6.9, -29.1 }, { 2.8, 11.8, -22.9, 2.3, 9.9, -24, 1.9, 7.7, -25.4, 1.8, 4.9, -25.6 }, { -4.2, 32.3, -16.9, -4.5, 35.7, -17.3, -5, 38.5, -20.1, -6.5, 39.1, -22.7 }, { 0.8, 34, -14.7, 0.9, 37.1, -14.9, 1.3, 39.7, -16.9, 1.9, 38.9, -19.8 } },
				{ { -0.8, 13.9, -27.6, -0.6, 9.3, -28.8, -0.2, 4.2, -28.6, -0.8, 7.5, -27.5 }, { 2.8, 11.6, -22.6, 2.4, 9.7, -23.7, 1.9, 7.5, -25.2, 1.8, 4.8, -25.5 }, { -4.1, 32.2, -18.2, -4.4, 35.6, -18.7, -5.1, 38.4, -21.3, -6.6, 38.8, -23.9 }, { 0.8, 34, -14.8, 0.9, 37.1, -14.9, 1.2, 39.7, -16.9, 1.7, 39.3, -19.9 } },
				{ { -0.7, 14.7, -28.4, -0.5, 10.1, -29.7, -0.2, 5, -29.3, -0.4, 5.2, -25.8 }, { 2.9, 11.6, -22.4, 2.5, 9.6, -23.5, 2, 7.5, -25, 1.9, 4.7, -25.4 }, { -3.9, 31.8, -20.4, -4.2, 35.1, -21.1, -4.8, 37.7, -24, -6.2, 37.6, -26.7 }, { 0.7, 34, -14.9, 0.8, 37.1, -15, 1.2, 39.6, -17.1, 1.8, 39, -20.0 } },
				{ { -0.7, 15.7, -29.2, -0.6, 11.1, -30.7, -0.3, 6, -30.3, -0.5, 5, -26.9 }, { 3, 11.6, -22.4, 2.5, 9.6, -23.4, 2.1, 7.4, -24.8, 2, 4.7, -25.3 }, { -3.5, 30.5, -23.4, -3.9, 33.7, -24.6, -4.5, 36.2, -27.6, -5.6, 35.7, -30.4 }, { 0.7, 34, -14.9, 0.7, 37.1, -15, 1.1, 39.7, -16.9, 1.8, 39.3, -19.9 } },
				{ { -0.8, 16.9, -29.9, -0.7, 12.4, -31.8, -0.5, 7.3, -31.6, -0.7, 5.7, -28.4 }, { 3.1, 11.7, -22.3, 2.6, 9.7, -23.3, 2.1, 7.5, -24.7, 2.1, 4.7, -25.2 }, { -3.1, 28, -26.6, -3.5, 30.8, -28.6, -4.1, 32.7, -32, -5.1, 31.7, -34.7 }, { 0.6, 34, -15, 0.7, 37.1, -15.2, 1, 39.6, -17.2, 1.6, 39.1, -20.2 } },
				{ { -0.8, 18.3, -30.6, -0.8, 14, -32.9, -0.6, 8.9, -33.1, -0.9, 6.9, -30.2 }, { 3.2, 11.8, -22.3, 2.7, 9.8, -23.3, 2.2, 7.5, -24.7, 2.2, 4.8, -25.2 }, { -2.7, 24.2, -29, -2.9, 26.1, -31.9, -3.4, 27.2, -35.6, -4.1, 25.7, -38.2 }, { 0.5, 33.9, -15.1, 0.6, 37, -15.1, 1, 39.7, -17, 1.8, 39.3, -19.9 } },
				{ { -0.9, 19.9, -31.3, -0.9, 16, -34, -0.8, 10.9, -34.8, -1.1, 8.5, -32.2 }, { 3.2, 11.8, -22.4, 2.8, 9.8, -23.3, 2.3, 7.6, -24.7, 2.3, 4.8, -25.1 }, { -2.2, 19.8, -30, -2.4, 20.3, -33.4, -2.7, 20, -37.3, -3.4, 17.8, -39.3 }, { 0.5, 33.9, -15.2, 0.6, 37, -15.3, 0.9, 39.6, -17.3, 1.7, 39.2, -20.2 } },
				{ { -0.9, 21.7, -31.7, -1, 18.3, -35, -1, 13.3, -36.5, -1.3, 10.6, -34.3 }, { 3.3, 11.8, -22.4, 2.8, 9.8, -23.3, 2.3, 7.5, -24.7, 2.3, 4.8, -25.0 }, { -1.8, 15.9, -29.4, -1.8, 14.9, -32.7, -2, 13.1, -36.2, -2.5, 10.3, -37.4 }, { 0.4, 33.9, -15.3, 0.4, 37, -15.3, 0.8, 39.6, -17.2, 1.5, 39.3, -20.2 } },
				{ { -1, 23.7, -32, -1.1, 20.8, -35.8, -1.2, 16.2, -38.1, -1.5, 13.1, -36.4 }, { 3.3, 11.8, -22.5, 2.9, 9.8, -23.4, 2.4, 7.5, -24.7, 2.3, 4.7, -25.0 }, { -1.5, 13.2, -28.2, -1.3, 11.2, -30.9, -1.2, 8.2, -33.5, -1.7, 5.2, -33.4 }, { 0.4, 33.8, -15.4, 0.5, 37, -15.6, 0.9, 39.6, -17.5, 1.8, 39.3, -20.4 } },
				{ { -1.1, 25.8, -31.9, -1.3, 23.7, -36.2, -1.4, 19.6, -39.3, -1.7, 16.2, -38.4 }, { 3.4, 11.9, -22.7, 2.9, 9.8, -23.6, 2.4, 7.5, -24.7, 2.3, 4.7, -24.9 }, { -1.3, 11.7, -27, -0.9, 9.2, -29.3, -0.6, 5.8, -31.2, -1, 3.2, -29.6 }, { 0.3, 33.8, -15.5, 0.4, 36.9, -15.6, 0.6, 39.5, -17.5, 1.4, 39.1, -20.4 } },
				{ { -1.1, 27.9, -31.5, -1.4, 26.7, -36.1, -1.6, 23.5, -40.1, -1.9, 20, -40.1 }, { 3.4, 11.9, -23, 2.9, 9.9, -23.8, 2.4, 7.5, -24.9, 2.3, 4.7, -24.9 }, { -1.2, 10.9, -26.1, -0.7, 8.1, -27.9, -0.2, 4.5, -29.5, -1, 6.2, -27.1 }, { 0.3, 33.8, -15.7, 0.4, 36.9, -15.8, 0.7, 39.5, -17.7, 1.5, 39.3, -20.7 } },
				{ { -1.3, 30, -30.7, -1.6, 30, -35.5, -1.8, 27.9, -40.2, -2.1, 24.6, -41.3 }, { 3.4, 12.1, -23.3, 2.9, 10, -24.1, 2.4, 7.6, -25, 2.4, 4.8, -24.9 }, { -1.2, 10.7, -25.8, -0.6, 7.7, -27.3, 0, 4.1, -28.9, -1, 5.8, -26.5 }, { 0.3, 33.7, -15.8, 0.3, 36.8, -15.8, 0.7, 39.4, -17.7, 1.5, 39, -20.6 } },
				{ { -1.5, 32, -29.5, -1.9, 33.3, -34.1, -2, 32.8, -39.2, -2.4, 30.1, -41.5 }, { 3.4, 12.3, -23.7, 2.9, 10.2, -24.4, 2.4, 7.8, -25.3, 2.4, 5, -25.0 }, { -1.2, 10.6, -25.7, -0.5, 7.4, -27.1, 0.2, 3.9, -28.7, 1.3, 6.3, -27.1 }, { 0.3, 33.7, -16, 0.3, 36.8, -16, 0.6, 39.5, -17.9, 1.3, 39.3, -20.8 } },
				{ { -2, 33.8, -27.9, -2.3, 36.4, -31.9, -2.4, 37.9, -36.8, -2.8, 36.4, -40.0 }, { 3.4, 12.6, -24.2, 2.9, 10.5, -24.9, 2.3, 8, -25.6, 2.4, 5.3, -25.1 }, { -1.1, 10.4, -25.8, -0.5, 7.3, -27.1, 0.3, 3.7, -28.6, 0.3, 6.8, -29.1 }, { 0.2, 33.6, -16, 0.3, 36.7, -16.1, 0.7, 39.3, -18.1, 1.4, 38.9, -21.0 } },
				{ { -2.7, 35.2, -25.9, -3, 39, -28.7, -3, 42.4, -32.6, -3.4, 42.5, -36.1 }, { 3.3, 13, -24.7, 2.9, 10.9, -25.4, 2.3, 8.3, -26, 2.5, 5.7, -25.3 }, { -1.1, 10.2, -25.6, -0.4, 7.1, -27.1, 0.3, 3.6, -28.7, 0.3, 6.6, -29.1 }, { 0.3, 33.6, -16.3, 0.3, 36.7, -16.4, 0.7, 39.4, -18.3, 1.4, 39.1, -21.2 } },
				{ { -3.6, 36.1, -23.5, -3.9, 40.7, -24.7, -3.8, 45.4, -26.9, -4.3, 47.2, -29.8 }, { 3.2, 13.4, -25.3, 2.8, 11.3, -26, 2.3, 8.7, -26.5, 2.5, 6.1, -25.6 }, { -1, 9.9, -25.4, -0.4, 6.9, -26.9, 0.3, 3.6, -28.8, 0.2, 6.6, -29.0 }, { 0.2, 33.5, -16.9, 0.3, 36.6, -17.1, 0.6, 39.2, -19.2, 1.2, 38.5, -22.1 } },
				{ { -4.7, 36.2, -21, -5, 41, -20.4, -4.8, 46.1, -20.3, -5.4, 49.2, -21.9 }, { 3.1, 13.9, -25.9, 2.7, 11.8, -26.6, 2.2, 9.2, -27.1, 2.6, 6.6, -26.1 }, { -1, 9.8, -25.1, -0.4, 6.8, -26.7, 0.3, 3.6, -28.9, -0.3, 6.6, -29.0 }, { 0.3, 33.4, -18.2, 0.3, 36.5, -18.4, 0.7, 39.1, -20.4, 1.2, 38.5, -23.3 } },
				{ { -5.9, 35.6, -18.6, -6.2, 39.8, -16.4, -5.9, 44.5, -14.2, -6.7, 47.9, -14.0 }, { 3.1, 14.4, -26.6, 2.7, 12.3, -27.4, 2.2, 9.8, -27.8, 2.6, 7.2, -26.7 }, { -1, 9.7, -25, -0.4, 6.7, -26.5, 0.2, 3.6, -28.9, -0.8, 6.5, -28.8 }, { 0.3, 33.1, -20.4, 0.4, 36.1, -20.9, 0.8, 38.6, -23.1, 1, 37.7, -26.0 } },
				{ { -7.2, 34.3, -16.6, -7.5, 37.6, -13.1, -7, 41.1, -9.4, -8.1, 44, -7.6 }, { 3, 15.1, -27.3, 2.7, 13.1, -28.2, 2.2, 10.5, -28.6, 2.7, 8, -27.5 }, { -1.1, 9.7, -24.9, -0.4, 6.7, -26.4, 0.2, 3.6, -28.8, -1.1, 6.4, -28.6 }, { 0.3, 32, -23.4, 0.5, 35, -24.3, 0.8, 37.3, -26.6, 0.9, 36.3, -29.5 } },
				{ { -8.4, 32.7, -15.2, -8.7, 34.9, -10.9, -8.2, 37.2, -6.3, -9.4, 38.9, -3.5 }, { 3, 15.9, -28, 2.7, 13.9, -29, 2.3, 11.3, -29.4, 2.9, 8.8, -28.4 }, { -1.2, 9.7, -24.8, -0.5, 6.6, -26.3, 0.2, 3.6, -28.7, -1.4, 6.2, -28.4 }, { 0.4, 29.7, -26.8, 0.6, 32.3, -28.4, 1, 34.2, -31.1, 1, 32.9, -33.9 } },
				{ { -9.4, 31.1, -14.3, -9.8, 32.3, -9.6, -9.2, 33.6, -4.7, -10.3, 34.1, -1.4 }, { 3.1, 16.9, -28.6, 2.8, 15, -29.8, 2.5, 12.4, -30.4, 3.1, 9.9, -29.5 }, { -1.2, 9.7, -24.8, -0.5, 6.7, -26.3, 0.1, 3.6, -28.6, -1.6, 6.1, -28.2 }, { 0.5, 26, -29.4, 0.7, 27.9, -31.9, 1, 29.1, -34.9, 0.8, 27.4, -37.5 } },
				{ { -10.3, 29.7, -13.8, -10.6, 30.1, -9, -10.1, 30.7, -4, -10.9, 30.3, -0.6 }, { 3.2, 18, -29.1, 3, 16.2, -30.5, 2.7, 13.7, -31.3, 3.4, 11.1, -30.6 }, { -1.3, 9.8, -24.9, -0.6, 6.7, -26.2, 0, 3.6, -28.6, -1.7, 6.1, -28.1 }, { 0.7, 21.6, -30.4, 0.8, 22.2, -33.5, 1.1, 22.2, -36.8, 0.9, 20, -38.8 } },
				{ { -10.9, 28.6, -13.6, -11.3, 28.5, -8.9, -10.7, 28.6, -3.7, -11.3, 27.7, -0.4 }, { 3.4, 19.2, -29.5, 3.2, 17.7, -31.1, 3, 15.2, -32.2, 3.7, 12.6, -31.7 }, { -1.4, 9.8, -24.9, -0.7, 6.7, -26.3, -0, 3.6, -28.5, -1.8, 6, -28.1 }, { 0.8, 17.7, -29.8, 0.9, 16.9, -32.9, 1.1, 15.7, -35.9, 0.9, 12.9, -37.1 } },
				{ { -11.3, 27.8, -13.6, -11.7, 27.4, -8.8, -11.2, 27.3, -3.7, -11.6, 26.1, -0.4 }, { 3.5, 20.6, -29.7, 3.5, 19.2, -31.6, 3.3, 16.9, -32.9, 4.1, 14.3, -32.6 }, { -1.5, 9.8, -25.1, -0.7, 6.7, -26.3, -0, 3.5, -28.5, -1.8, 6, -28.1 }, { 1, 15.1, -28.4, 1, 13.2, -30.9, 1.1, 11, -33.3, 0.8, 7.9, -33.5 } },
				{ { -11.6, 27.3, -13.6, -12, 26.8, -8.9, -11.5, 26.5, -3.8, -11.8, 25.2, -0.5 }, { 3.7, 21.9, -29.7, 3.7, 20.9, -31.7, 3.6, 18.8, -33.3, 4.4, 16.1, -33.4 }, { -1.5, 9.9, -25.2, -0.8, 6.8, -26.4, -0, 3.4, -28.4, -1.8, 5.9, -28.1 }, { 1.1, 13.6, -27.1, 1, 11.2, -29, 0.9, 8.5, -30.8, 0.6, 5.5, -30.0 } },
				{ { -11.7, 27.1, -13.7, -12.2, 26.5, -8.9, -11.7, 26.1, -3.8, -12, 24.7, -0.6 }, { 4, 23.2, -29.5, 4, 22.5, -31.6, 3.9, 20.6, -33.5, 4.8, 18, -33.9 }, { -1.6, 10, -25.5, -0.8, 6.8, -26.6, -0, 3.4, -28.3, -1.8, 5.9, -28.2 }, { 1.2, 13, -26.2, 1, 10.3, -27.7, 0.8, 7.4, -29.2, 0.4, 4.6, -28.0 } },
				{ { -11.8, 26.9, -13.7, -12.3, 26.3, -9, -11.9, 26, -3.9, -12.1, 24.5, -0.7 }, { 4.2, 24.3, -29.1, 4.3, 23.8, -31.3, 4.2, 22.1, -33.4, 5.2, 19.6, -34.2 }, { -1.6, 10.2, -25.8, -0.9, 7, -26.8, -0, 3.4, -28.2, -1.8, 5.9, -28.3 }, { 1.2, 12.7, -25.7, 0.9, 9.9, -26.9, 0.7, 6.9, -28.3, 0.2, 4.1, -27.2 } },
				{ { -11.9, 26.9, -13.8, -12.4, 26.2, -9, -12, 25.9, -3.9, -12.2, 24.5, -0.7 }, { 4.4, 24.9, -28.8, 4.5, 24.6, -31, 4.5, 23.1, -33.3, 5.5, 20.8, -34.4 }, { -1.7, 10.4, -26.1, -0.9, 7.1, -27, -0, 3.5, -28.1, -1.7, 6, -28.5 }, { 1.2, 12.6, -25.6, 0.9, 9.7, -26.6, 0.6, 6.7, -27.8, 0.2, 3.7, -27.1 } },
				{ { -11.9, 26.8, -13.8, -12.5, 26.2, -9.1, -12, 25.9, -4, -12.2, 24.4, -0.8 }, { 4.6, 25, -28.7, 4.7, 24.7, -31, 4.6, 23.4, -33.3, 5.6, 21.3, -34.7 }, { -1.7, 10.6, -26.5, -0.9, 7.4, -27.3, -0, 3.6, -28, 0.6, 6.6, -28.3 }, { 1.3, 12.5, -25.6, 1, 9.6, -26.6, 0.6, 6.5, -27.6, 0.2, 3.5, -27.1 } },
				{ { -11.9, 26.8, -13.9, -12.5, 26.2, -9.1, -12.1, 25.9, -4, -12.3, 24.4, -0.8 }, { 4.8, 24.4, -29, 4.8, 24.1, -31.2, 4.7, 22.9, -33.6, 5.7, 20.9, -35.3 }, { -1.7, 10.9, -26.9, -1, 7.7, -27.7, -0, 3.9, -28, -2, 6.2, -28.0 }, { 1.3, 12.4, -25.4, 1, 9.4, -26.5, 0.7, 6.4, -27.6, 0.2, 3.4, -27.1 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.2, 25.8, -4.1, -12.4, 24.4, -0.8 }, { 4.8, 23, -29.5, 4.9, 22.6, -31.7, 4.7, 21.6, -34.2, 5.6, 19.7, -35.9 }, { -1.8, 11.3, -27.4, -1.1, 8.1, -28.1, -0.1, 4.2, -28.2, -1.6, 6.6, -27.0 }, { 1.4, 12.2, -25.1, 1.1, 9.3, -26.2, 0.8, 6.3, -27.6, 0.3, 3.3, -27.3 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.3, 25.8, -4.1, -12.5, 24.4, -0.9 }, { 4.9, 20.9, -29.8, 4.9, 20.3, -32, 4.6, 19.4, -34.5, 5.4, 17.6, -36.4 }, { -1.9, 11.9, -28, -1.1, 8.6, -28.8, -0.2, 4.8, -28.6, -0.6, 4.4, -25.6 }, { 1.4, 12.1, -24.8, 1.1, 9.2, -25.9, 0.8, 6.3, -27.4, 0.3, 3.3, -27.4 } },
				{ { -12.1, 26.7, -13.9, -12.7, 26.1, -9.2, -12.4, 25.8, -4.1, -12.6, 24.4, -0.9 }, { 5, 18.4, -29.6, 4.9, 17.6, -31.8, 4.6, 16.8, -34.3, 5.2, 15, -36.3 }, { -2, 12.5, -28.6, -1.3, 9.2, -29.4, -0.4, 5.5, -29.1, -0.7, 4, -26.4 }, { 1.5, 12.1, -24.6, 1.1, 9.2, -25.7, 0.8, 6.3, -27.2, 0.4, 3.3, -27.6 } },
				{ { -12.1, 26.6, -14, -12.8, 26, -9.2, -12.4, 25.7, -4.1, -12.7, 24.4, -0.9 }, { 5, 15.7, -28.7, 4.9, 14.7, -30.8, 4.5, 14, -33.3, 4.9, 12.3, -35.4 }, { -2.2, 13.3, -29.2, -1.6, 10.1, -30.1, -0.7, 6.2, -29.8, -1.1, 4.4, -27.4 }, { 1.5, 12.1, -24.5, 1.1, 9.2, -25.5, 0.8, 6.4, -27.1, 0.4, 3.4, -27.7 } },
				{ { -12.2, 26.6, -14, -12.8, 26, -9.3, -12.5, 25.7, -4.1, -12.8, 24.3, -0.9 }, { 5.2, 13.3, -27.1, 4.9, 12.2, -29.1, 4.5, 11.6, -31.7, 4.7, 10, -33.9 }, { -2.4, 14.3, -29.7, -1.9, 11.1, -30.9, -1.2, 7.2, -30.8, -1.7, 5.2, -28.6 }, { 1.5, 12.2, -24.5, 1.1, 9.3, -25.5, 0.8, 6.4, -27, 0.4, 3.4, -27.7 } },
				{ { -12.2, 26.6, -14, -12.9, 26, -9.3, -12.6, 25.7, -4.1, -12.9, 24.3, -0.9 }, { 5.3, 11.3, -25.1, 5, 10.1, -27.1, 4.6, 9.7, -29.7, 4.4, 8.2, -32.0 }, { -2.7, 15.4, -30.2, -2.3, 12.3, -31.8, -1.6, 8.5, -31.9, -2.2, 6.2, -30.0 }, { 1.4, 12.3, -24.5, 1.1, 9.3, -25.5, 0.8, 6.4, -27, 0.5, 3.5, -27.7 } },
				{ { -12.3, 26.5, -14, -12.9, 25.9, -9.3, -12.7, 25.6, -4.1, -13, 24.3, -0.9 }, { 5.3, 9.8, -23.1, 5, 8.6, -25, 4.5, 8.3, -27.6, 4.1, 6.9, -30.0 }, { -3, 16.7, -30.7, -2.7, 13.8, -32.6, -2.1, 10, -33.1, -2.8, 7.5, -31.5 }, { 1.4, 12.3, -24.5, 1.1, 9.4, -25.5, 0.7, 6.5, -27, 0.5, 3.5, -27.6 } },
				{ { -12.3, 26.5, -14, -13, 25.9, -9.3, -12.7, 25.6, -4.1, -13.1, 24.2, -0.9 }, { 5.1, 8.7, -21.5, 4.8, 7.5, -23.3, 4.3, 7.3, -26, 3.7, 6.1, -28.4 }, { -3.3, 18.2, -31, -3.1, 15.6, -33.3, -2.6, 11.8, -34.3, -3.4, 9.2, -33.1 }, { 1.3, 12.4, -24.6, 1, 9.4, -25.6, 0.7, 6.5, -27, 0.5, 3.5, -27.5 } },
				{ { -12.3, 26.5, -14, -13, 25.8, -9.3, -12.8, 25.5, -4.1, -13.1, 24.2, -0.9 }, { 4.8, 7.9, -20.4, 4.5, 6.7, -22.3, 4, 6.6, -24.9, 3.3, 5.5, -27.4 }, { -3.6, 19.7, -31.1, -3.5, 17.6, -33.8, -3.1, 14, -35.3, -4, 11.2, -34.5 }, { 1.3, 12.4, -24.7, 0.9, 9.5, -25.7, 0.6, 6.5, -27, 0.4, 3.5, -27.4 } },
				{ { -12.4, 26.4, -14, -13.1, 25.8, -9.3, -12.9, 25.5, -4.1, -13.2, 24.1, -0.9 }, { 4.5, 7.4, -19.8, 4.2, 6.2, -21.7, 3.7, 6.1, -24.3, 3, 5.1, -26.8 }, { -3.9, 21.3, -31, -3.9, 19.6, -34, -3.6, 16.3, -36, -4.5, 13.4, -35.7 }, { 1.2, 12.5, -24.9, 0.9, 9.6, -25.8, 0.6, 6.6, -27.1, 0.4, 3.5, -27.3 } },
			},
			[34] = {
				{ { -1.1, 13.6, -25.9, -0.8, 10.2, -29.2, -0.5, 6.6, -32.9, -0.3, 3.2, -33.9 }, { 5.2, 31.7, -15.3, 5.3, 33.9, -15.6, 5.7, 35.8, -17.4, 7, 36.2, -19.8 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.3, 38.9, -17.9, -6.9, 39.4, -20.4 }, { 1.1, 34.5, -13.1, 1.3, 37.6, -13.5, 1.7, 39.9, -15.8, 2.1, 38.8, -18.6 } },
				{ { -1.2, 13.4, -25.7, -0.9, 9.9, -29, -0.6, 6.5, -32.8, -0.4, 3.2, -34.0 }, { 5.1, 31.6, -16.4, 5.3, 33.8, -16.7, 5.7, 35.7, -18.6, 7.1, 35.9, -20.9 }, { -4.4, 32.8, -14.7, -4.7, 36.2, -15.2, -5.2, 39, -17.9, -6.6, 39.7, -20.5 }, { 1.2, 34.5, -13.2, 1.4, 37.6, -13.6, 1.8, 39.9, -15.8, 2.3, 39, -18.7 } },
				{ { -1.2, 13.3, -25.5, -0.9, 9.7, -28.7, -0.6, 6.3, -32.6, -0.4, 3.2, -34.1 }, { 4.8, 31.3, -18.2, 5, 33.5, -18.7, 5.4, 35.2, -20.6, 6.6, 35, -23.1 }, { -4.3, 32.7, -14.7, -4.6, 36.1, -15.2, -5.2, 38.9, -17.9, -6.8, 39.4, -20.5 }, { 1.1, 34.5, -13.2, 1.3, 37.5, -13.6, 1.7, 39.9, -15.9, 2.1, 38.8, -18.7 } },
				{ { -1.3, 13.2, -25.5, -0.9, 9.6, -28.6, -0.6, 6.2, -32.5, -0.5, 3.2, -34.2 }, { 4.6, 30.3, -20.6, 4.8, 32.4, -21.4, 5.2, 34.1, -23.4, 6.2, 33.7, -25.9 }, { -4.4, 32.7, -14.8, -4.6, 36.1, -15.2, -5.2, 39, -17.8, -6.8, 39.8, -20.3 }, { 1.1, 34.4, -13.3, 1.3, 37.5, -13.7, 1.7, 39.9, -15.9, 2.1, 39.1, -18.8 } },
				{ { -1.3, 13.2, -25.5, -1, 9.6, -28.6, -0.6, 6.2, -32.4, -0.6, 3.2, -34.3 }, { 4.2, 28.5, -23.2, 4.5, 30.4, -24.4, 4.8, 31.7, -26.7, 5.8, 30.8, -29.1 }, { -4.3, 32.7, -14.8, -4.6, 36.1, -15.3, -5.1, 38.9, -18, -6.5, 39.6, -20.6 }, { 1.1, 34.4, -13.4, 1.3, 37.5, -13.8, 1.7, 39.9, -16, 2.2, 38.9, -18.9 } },
				{ { -1.3, 13.3, -25.6, -0.9, 9.6, -28.6, -0.6, 6.2, -32.4, -0.6, 3.2, -34.3 }, { 3.9, 25.7, -25.3, 4.1, 27.1, -27, 4.4, 28.1, -29.5, 5.1, 26.8, -31.8 }, { -4.3, 32.7, -14.8, -4.5, 36.1, -15.2, -5.1, 39, -17.8, -6.7, 39.9, -20.2 }, { 1.1, 34.4, -13.5, 1.3, 37.5, -13.8, 1.6, 40, -15.9, 2, 39.1, -18.9 } },
				{ { -1.3, 13.3, -25.7, -0.9, 9.6, -28.7, -0.6, 6.1, -32.5, -0.6, 3.1, -34.3 }, { 3.7, 22.4, -26.4, 3.7, 23.2, -28.5, 4, 23.4, -31.2, 4.6, 21.7, -33.2 }, { -4.3, 32.7, -14.9, -4.5, 36, -15.4, -5.1, 38.9, -18.1, -6.6, 39.6, -20.6 }, { 1.1, 34.4, -13.6, 1.3, 37.5, -13.9, 1.7, 39.9, -16.1, 2.1, 39, -19.0 } },
				{ { -1.3, 13.4, -25.9, -1, 9.7, -28.8, -0.6, 6.1, -32.5, -0.6, 3.1, -34.4 }, { 3.4, 19.3, -26.5, 3.4, 19.3, -28.8, 3.5, 18.9, -31.4, 4.1, 16.7, -33.1 }, { -4.2, 32.6, -15, -4.4, 36, -15.4, -5, 39, -17.9, -6.4, 39.9, -20.5 }, { 1.1, 34.3, -13.7, 1.2, 37.4, -14, 1.6, 39.9, -16.1, 2.1, 39.1, -19.0 } },
				{ { -1.3, 13.5, -26.1, -1, 9.7, -29, -0.7, 6.1, -32.6, -0.7, 3, -34.4 }, { 3.3, 17, -26.1, 3.2, 16.3, -28.2, 3.1, 15.3, -30.7, 3.5, 12.9, -32.0 }, { -4.3, 32.6, -15.2, -4.6, 36, -15.7, -5.2, 38.8, -18.3, -6.8, 39.6, -20.8 }, { 1.1, 34.3, -13.9, 1.2, 37.4, -14.2, 1.6, 39.8, -16.4, 1.9, 39, -19.3 } },
				{ { -1.3, 13.6, -26.3, -1, 9.8, -29.2, -0.7, 6.1, -32.7, -0.7, 3, -34.4 }, { 3.1, 15.5, -25.5, 3, 14.4, -27.5, 2.8, 13, -29.7, 3.1, 10.4, -30.7 }, { -4.2, 32.5, -15.3, -4.4, 36, -15.7, -4.9, 38.9, -18.2, -6.4, 39.8, -20.8 }, { 1, 34.2, -14, 1.1, 37.3, -14.2, 1.5, 39.8, -16.3, 2, 39, -19.2 } },
				{ { -1.3, 13.8, -26.6, -1, 10, -29.5, -0.6, 6.1, -32.8, -0.7, 2.9, -34.3 }, { 3.1, 14.7, -25.1, 2.8, 13.3, -26.9, 2.6, 11.7, -28.9, 2.8, 9.1, -29.8 }, { -4.3, 32.5, -15.6, -4.6, 35.9, -16, -5.1, 38.8, -18.6, -6.6, 39.7, -21.1 }, { 1, 34.2, -14.2, 1.2, 37.3, -14.4, 1.5, 39.8, -16.6, 1.9, 39.1, -19.5 } },
				{ { -1.3, 14.1, -27, -1, 10.2, -29.8, -0.6, 6.2, -32.9, -0.6, 2.8, -34.1 }, { 3, 14.4, -25, 2.7, 12.9, -26.6, 2.4, 11.1, -28.5, 2.7, 8.5, -29.4 }, { -4.2, 32.5, -15.6, -4.4, 35.9, -16, -5, 38.8, -18.5, -6.6, 39.6, -21.0 }, { 0.9, 34.1, -14.3, 1, 37.3, -14.5, 1.4, 39.8, -16.6, 1.7, 39, -19.5 } },
				{ { -1.2, 14.4, -27.4, -0.9, 10.5, -30.1, -0.6, 6.3, -33.1, -0.6, 2.8, -33.8 }, { 3, 14.3, -25.1, 2.7, 12.7, -26.6, 2.3, 10.8, -28.4, 2.5, 8.2, -29.3 }, { -4.3, 32.5, -15.9, -4.5, 35.9, -16.3, -5, 38.8, -18.8, -6.4, 39.8, -21.3 }, { 1, 34.1, -14.4, 1.1, 37.2, -14.7, 1.5, 39.8, -16.7, 2, 39.1, -19.6 } },
				{ { -1.1, 14.7, -27.8, -0.8, 10.8, -30.5, -0.5, 6.4, -33.2, -0.5, 2.9, -33.5 }, { 3, 14.2, -25.1, 2.7, 12.5, -26.6, 2.3, 10.6, -28.4, 2.5, 8, -29.2 }, { -4.2, 32.4, -16, -4.5, 35.8, -16.4, -5.1, 38.7, -18.9, -6.6, 39.5, -21.5 }, { 0.9, 34.1, -14.5, 1, 37.2, -14.7, 1.3, 39.7, -16.8, 1.7, 38.9, -19.7 } },
				{ { -1, 15.2, -28.3, -0.8, 11.2, -31, -0.4, 6.7, -33.4, -0.5, 3.2, -33.1 }, { 3, 13.9, -25, 2.7, 12.3, -26.6, 2.3, 10.4, -28.4, 2.5, 7.8, -29.2 }, { -4.3, 32.4, -16.3, -4.6, 35.8, -16.7, -5.1, 38.7, -19.2, -6.7, 39.7, -21.7 }, { 0.9, 34.1, -14.6, 1, 37.2, -14.8, 1.3, 39.8, -16.8, 1.8, 39.2, -19.8 } },
				{ { -0.9, 15.7, -28.8, -0.7, 11.7, -31.5, -0.4, 7, -33.7, -0.4, 3.6, -32.8 }, { 3.1, 13.7, -24.9, 2.7, 12.1, -26.4, 2.3, 10.2, -28.3, 2.5, 7.6, -29.2 }, { -4.2, 32.4, -16.8, -4.5, 35.7, -17.3, -5, 38.5, -20, -6.5, 39.1, -22.6 }, { 0.8, 34, -14.7, 0.9, 37.1, -14.9, 1.3, 39.7, -16.9, 1.9, 38.9, -19.8 } },
				{ { -0.8, 16.3, -29.4, -0.6, 12.3, -32, -0.3, 7.6, -34, -0.4, 4.3, -32.6 }, { 3.1, 13.5, -24.7, 2.7, 11.9, -26.2, 2.3, 10, -28.1, 2.5, 7.4, -29.1 }, { -4.2, 32.3, -18.1, -4.5, 35.6, -18.6, -5.1, 38.5, -21.2, -6.7, 38.9, -23.8 }, { 0.8, 34, -14.8, 0.9, 37.1, -14.9, 1.2, 39.7, -16.9, 1.7, 39.3, -19.9 } },
				{ { -0.8, 17.1, -29.9, -0.6, 13.1, -32.6, -0.4, 8.3, -34.4, -0.5, 5.2, -32.7 }, { 3.1, 13.4, -24.6, 2.8, 11.8, -26, 2.4, 9.9, -28, 2.5, 7.4, -29.0 }, { -3.9, 31.9, -20.1, -4.3, 35.2, -20.9, -4.8, 37.8, -23.7, -6.2, 37.7, -26.5 }, { 0.7, 34, -14.9, 0.8, 37.1, -15, 1.2, 39.6, -17.1, 1.8, 39, -20.0 } },
				{ { -0.8, 18.1, -30.4, -0.7, 14.2, -33.3, -0.5, 9.3, -34.9, -0.6, 6.3, -33.1 }, { 3.2, 13.4, -24.5, 2.8, 11.7, -26, 2.4, 9.9, -27.9, 2.6, 7.3, -28.9 }, { -3.6, 30.9, -22.9, -3.9, 34.1, -24.1, -4.5, 36.6, -27.1, -5.7, 36.2, -29.8 }, { 0.7, 34, -14.9, 0.7, 37.1, -15, 1.1, 39.7, -16.9, 1.8, 39.3, -19.9 } },
				{ { -0.9, 19.3, -30.9, -0.8, 15.5, -33.9, -0.6, 10.7, -35.6, -0.8, 7.7, -33.8 }, { 3.2, 13.5, -24.5, 2.8, 11.8, -26, 2.4, 9.9, -27.8, 2.6, 7.4, -28.8 }, { -3.2, 28.8, -26, -3.6, 31.6, -27.9, -4.1, 33.6, -31.3, -5.3, 32.7, -34.0 }, { 0.6, 34, -15, 0.7, 37.1, -15.2, 1, 39.6, -17.2, 1.6, 39.1, -20.2 } },
				{ { -0.9, 20.6, -31.3, -0.9, 17.2, -34.6, -0.8, 12.4, -36.5, -1, 9.3, -34.8 }, { 3.2, 13.6, -24.6, 2.8, 11.9, -26, 2.4, 10, -27.8, 2.7, 7.4, -28.8 }, { -2.8, 25.6, -28.5, -3, 27.7, -31.3, -3.5, 29, -34.9, -4.4, 27.6, -37.5 }, { 0.5, 33.9, -15.1, 0.6, 37, -15.1, 1, 39.7, -17, 1.8, 39.3, -19.9 } },
				{ { -1, 22.2, -31.7, -1, 19.1, -35.3, -0.9, 14.4, -37.5, -1.2, 11.3, -36.0 }, { 3.3, 13.7, -24.6, 2.9, 11.9, -26, 2.4, 10, -27.8, 2.7, 7.5, -28.8 }, { -2.4, 21.8, -29.9, -2.6, 22.8, -33.2, -2.9, 22.9, -37.1, -3.6, 20.8, -39.3 }, { 0.5, 33.9, -15.2, 0.6, 37, -15.3, 0.9, 39.6, -17.3, 1.7, 39.2, -20.2 } },
				{ { -1, 23.9, -31.8, -1.1, 21.2, -35.8, -1.1, 16.8, -38.5, -1.4, 13.5, -37.2 }, { 3.3, 13.7, -24.7, 2.9, 11.9, -26.1, 2.5, 10, -27.9, 2.8, 7.4, -28.8 }, { -2, 18.2, -30.1, -2.1, 18, -33.5, -2.2, 16.9, -37.3, -2.8, 14.3, -38.8 }, { 0.4, 33.9, -15.3, 0.4, 37, -15.3, 0.8, 39.6, -17.2, 1.5, 39.3, -20.2 } },
				{ { -1.1, 25.7, -31.8, -1.2, 23.6, -36.1, -1.3, 19.6, -39.3, -1.6, 16.1, -38.5 }, { 3.4, 13.7, -24.8, 3, 12, -26.2, 2.6, 10, -27.9, 2.8, 7.4, -28.8 }, { -1.8, 15.6, -29.5, -1.7, 14.3, -32.7, -1.6, 12.2, -36, -2.1, 9.3, -36.9 }, { 0.4, 33.8, -15.4, 0.5, 37, -15.6, 0.9, 39.6, -17.5, 1.8, 39.3, -20.4 } },
				{ { -1.1, 27.5, -31.5, -1.3, 26.1, -36.1, -1.4, 22.7, -39.9, -1.8, 19.2, -39.7 }, { 3.4, 13.8, -25, 3, 12, -26.3, 2.6, 10, -28.1, 2.8, 7.4, -28.9 }, { -1.6, 13.9, -28.7, -1.4, 12, -31.6, -1.1, 9.5, -34.6, -1.5, 6.5, -34.9 }, { 0.3, 33.8, -15.5, 0.4, 36.9, -15.6, 0.6, 39.5, -17.5, 1.4, 39.1, -20.4 } },
				{ { -1.2, 29.3, -30.9, -1.5, 28.8, -35.7, -1.6, 26.2, -40.1, -2, 22.7, -40.6 }, { 3.5, 13.9, -25.2, 3.1, 12.1, -26.5, 2.6, 10.1, -28.2, 2.9, 7.5, -29.0 }, { -1.5, 13.1, -28.2, -1.2, 10.8, -30.8, -0.8, 8.1, -33.6, -1.1, 5.1, -33.8 }, { 0.3, 33.8, -15.7, 0.4, 36.9, -15.8, 0.7, 39.5, -17.7, 1.5, 39.3, -20.7 } },
				{ { -1.3, 31.1, -30, -1.6, 31.7, -34.7, -1.8, 30.2, -39.7, -2.2, 27.1, -41.2 }, { 3.5, 14.1, -25.5, 3.1, 12.3, -26.8, 2.6, 10.2, -28.4, 2.9, 7.6, -29.1 }, { -1.5, 12.7, -28, -1.1, 10.3, -30.3, -0.6, 7.4, -33, -0.8, 4.4, -33.5 }, { 0.3, 33.7, -15.8, 0.3, 36.8, -15.8, 0.7, 39.4, -17.7, 1.5, 39, -20.6 } },
				{ { -1.6, 32.9, -28.7, -1.9, 34.6, -33.2, -2.1, 34.7, -38.3, -2.5, 32.2, -40.8 }, { 3.4, 14.3, -25.8, 3.1, 12.5, -27.1, 2.6, 10.4, -28.7, 2.9, 7.7, -29.2 }, { -1.5, 12.6, -28, -1, 10, -30.2, -0.4, 7.1, -32.8, -0.7, 4.1, -33.4 }, { 0.3, 33.7, -16, 0.3, 36.8, -16, 0.6, 39.5, -17.9, 1.3, 39.3, -20.8 } },
				{ { -2, 34.4, -27.1, -2.4, 37.4, -30.9, -2.5, 39.2, -35.7, -2.9, 38, -39.0 }, { 3.4, 14.6, -26.2, 3, 12.8, -27.5, 2.6, 10.7, -29, 2.9, 7.9, -29.4 }, { -1.5, 12.5, -28.1, -0.9, 9.8, -30.2, -0.3, 6.9, -32.7, -0.6, 3.9, -33.5 }, { 0.2, 33.6, -16, 0.3, 36.7, -16.1, 0.7, 39.3, -18.1, 1.4, 38.9, -21.0 } },
				{ { -2.7, 35.6, -25.2, -3, 39.6, -27.7, -3, 43.2, -31.5, -3.5, 43.6, -34.9 }, { 3.3, 15, -26.6, 3, 13.2, -27.9, 2.5, 11, -29.3, 2.9, 8.2, -29.7 }, { -1.4, 12.2, -28, -0.9, 9.6, -30.2, -0.3, 6.7, -32.8, -0.5, 3.8, -33.5 }, { 0.3, 33.6, -16.3, 0.3, 36.7, -16.4, 0.7, 39.4, -18.2, 1.4, 39.1, -21.2 } },
				{ { -3.6, 36.3, -22.9, -3.9, 41, -23.9, -3.8, 45.7, -25.8, -4.3, 47.8, -28.6 }, { 3.3, 15.4, -27.1, 2.9, 13.6, -28.4, 2.5, 11.3, -29.7, 2.9, 8.6, -30.0 }, { -1.4, 11.9, -27.8, -0.9, 9.4, -30.1, -0.3, 6.6, -32.8, -0.5, 3.6, -33.6 }, { 0.2, 33.5, -16.9, 0.3, 36.6, -17.1, 0.6, 39.2, -19.1, 1.2, 38.6, -22.1 } },
				{ { -4.7, 36.3, -20.5, -5, 41, -19.7, -4.8, 46.1, -19.5, -5.5, 49.3, -20.9 }, { 3.2, 15.9, -27.5, 2.9, 14.1, -28.9, 2.5, 11.8, -30.2, 3, 9.1, -30.4 }, { -1.4, 11.7, -27.6, -0.8, 9.2, -29.9, -0.2, 6.4, -32.7, -0.5, 3.6, -33.7 }, { 0.3, 33.4, -18.1, 0.3, 36.6, -18.3, 0.7, 39.1, -20.2, 1.3, 38.5, -23.2 } },
				{ { -5.9, 35.6, -18.2, -6.2, 39.7, -15.9, -5.9, 44.3, -13.6, -6.8, 47.7, -13.3 }, { 3.2, 16.4, -28, 2.9, 14.7, -29.4, 2.5, 12.4, -30.7, 3, 9.7, -30.8 }, { -1.4, 11.6, -27.5, -0.8, 9, -29.7, -0.3, 6.4, -32.5, -0.5, 3.6, -33.7 }, { 0.3, 33.2, -20.1, 0.4, 36.3, -20.6, 0.8, 38.7, -22.8, 1.1, 37.8, -25.7 } },
				{ { -7.2, 34.3, -16.4, -7.5, 37.5, -12.8, -7.1, 40.9, -9, -8.2, 43.7, -7.2 }, { 3.1, 17.1, -28.5, 2.9, 15.4, -30, 2.5, 13.1, -31.3, 3.1, 10.4, -31.3 }, { -1.4, 11.6, -27.4, -0.9, 8.9, -29.6, -0.3, 6.3, -32.4, -0.5, 3.6, -33.8 }, { 0.4, 32.3, -23, 0.5, 35.3, -23.8, 0.9, 37.7, -26.1, 0.9, 36.7, -29.0 } },
				{ { -8.4, 32.7, -15, -8.7, 34.8, -10.7, -8.2, 37, -6.1, -9.4, 38.6, -3.2 }, { 3.2, 17.9, -29, 2.9, 16.3, -30.5, 2.6, 14, -31.9, 3.2, 11.4, -31.9 }, { -1.5, 11.6, -27.4, -0.9, 8.9, -29.5, -0.3, 6.3, -32.3, -0.6, 3.6, -33.7 }, { 0.5, 30.5, -26.1, 0.6, 33.1, -27.7, 1, 35, -30.3, 1.1, 33.8, -33.1 } },
				{ { -9.5, 31.1, -14.2, -9.8, 32.2, -9.5, -9.3, 33.4, -4.6, -10.3, 33.9, -1.2 }, { 3.2, 18.9, -29.3, 3, 17.4, -31, 2.7, 15.1, -32.4, 3.4, 12.5, -32.5 }, { -1.6, 11.6, -27.4, -1, 9, -29.5, -0.3, 6.3, -32.3, -0.6, 3.6, -33.7 }, { 0.6, 27.3, -28.8, 0.7, 29.4, -31.2, 1, 30.7, -34.2, 0.9, 29.1, -36.7 } },
				{ { -10.3, 29.7, -13.8, -10.6, 30, -9, -10.1, 30.6, -3.9, -10.9, 30.2, -0.5 }, { 3.3, 19.9, -29.6, 3.2, 18.6, -31.4, 2.9, 16.4, -32.9, 3.6, 13.8, -33.1 }, { -1.6, 11.7, -27.4, -1, 9, -29.5, -0.4, 6.3, -32.3, -0.7, 3.6, -33.7 }, { 0.7, 23.5, -30.3, 0.8, 24.5, -33.3, 1.1, 24.8, -36.5, 1, 22.7, -38.7 } },
				{ { -10.9, 28.6, -13.6, -11.3, 28.5, -8.8, -10.8, 28.6, -3.7, -11.3, 27.6, -0.4 }, { 3.5, 21, -29.7, 3.4, 19.9, -31.6, 3.1, 17.8, -33.3, 3.9, 15.2, -33.6 }, { -1.7, 11.7, -27.5, -1.1, 9, -29.6, -0.5, 6.3, -32.3, -0.8, 3.5, -33.6 }, { 0.8, 19.9, -30.4, 0.9, 19.7, -33.5, 1.1, 19, -36.7, 1, 16.3, -38.3 } },
				{ { -11.3, 27.8, -13.6, -11.7, 27.4, -8.8, -11.2, 27.3, -3.7, -11.6, 26.1, -0.4 }, { 3.7, 22.2, -29.7, 3.6, 21.3, -31.7, 3.4, 19.4, -33.6, 4.3, 16.8, -34.1 }, { -1.8, 11.8, -27.6, -1.2, 9.1, -29.7, -0.5, 6.3, -32.3, -0.8, 3.5, -33.6 }, { 1, 17.2, -29.7, 1, 16, -32.6, 1, 14.4, -35.4, 0.8, 11.5, -36.3 } },
				{ { -11.6, 27.3, -13.6, -12, 26.8, -8.9, -11.5, 26.5, -3.8, -11.8, 25.1, -0.5 }, { 3.9, 23.4, -29.5, 3.9, 22.7, -31.6, 3.7, 21, -33.7, 4.6, 18.5, -34.4 }, { -1.8, 11.9, -27.8, -1.2, 9.2, -29.8, -0.5, 6.3, -32.4, -0.8, 3.5, -33.6 }, { 1.1, 15.6, -28.8, 1, 13.8, -31.3, 0.9, 11.7, -33.8, 0.7, 8.7, -34.2 } },
				{ { -11.7, 27.1, -13.7, -12.2, 26.5, -8.9, -11.7, 26.1, -3.8, -12, 24.7, -0.6 }, { 4.1, 24.5, -29.1, 4.1, 24.1, -31.3, 4, 22.5, -33.5, 5, 20.1, -34.5 }, { -1.9, 12, -28, -1.3, 9.3, -30, -0.6, 6.3, -32.5, -0.8, 3.5, -33.5 }, { 1.1, 14.8, -28.1, 0.9, 12.6, -30.3, 0.8, 10.2, -32.6, 0.5, 7.2, -32.9 } },
				{ { -11.8, 26.9, -13.7, -12.3, 26.3, -9, -11.9, 26, -3.9, -12.1, 24.5, -0.7 }, { 4.3, 25.3, -28.7, 4.4, 25.1, -30.9, 4.3, 23.8, -33.2, 5.3, 21.5, -34.5 }, { -1.9, 12.2, -28.3, -1.3, 9.5, -30.2, -0.6, 6.4, -32.6, -0.8, 3.5, -33.4 }, { 1.1, 14.5, -27.8, 0.9, 12, -29.8, 0.7, 9.6, -31.9, 0.4, 6.5, -32.2 } },
				{ { -11.9, 26.9, -13.8, -12.4, 26.2, -9, -12, 25.9, -3.9, -12.2, 24.5, -0.7 }, { 4.5, 25.8, -28.4, 4.6, 25.7, -30.6, 4.5, 24.6, -33, 5.6, 22.5, -34.5 }, { -2, 12.5, -28.6, -1.3, 9.7, -30.5, -0.6, 6.6, -32.7, -0.9, 3.6, -33.3 }, { 1.2, 14.4, -27.8, 0.9, 11.8, -29.6, 0.6, 9.2, -31.5, 0.3, 6.2, -31.9 } },
				{ { -11.9, 26.8, -13.8, -12.5, 26.2, -9.1, -12, 25.9, -4, -12.2, 24.4, -0.8 }, { 4.7, 25.7, -28.4, 4.8, 25.7, -30.6, 4.7, 24.7, -33.1, 5.7, 22.7, -34.8 }, { -2, 12.8, -28.9, -1.4, 10, -30.8, -0.6, 6.8, -32.8, -0.9, 3.7, -33.2 }, { 1.2, 14.2, -27.8, 0.9, 11.7, -29.5, 0.6, 9, -31.5, 0.3, 6, -31.8 } },
				{ { -11.9, 26.8, -13.9, -12.5, 26.2, -9.1, -12.1, 25.9, -4, -12.3, 24.4, -0.8 }, { 4.8, 25, -28.7, 4.9, 24.9, -31, 4.8, 24, -33.5, 5.8, 22.2, -35.3 }, { -2.1, 13.2, -29.2, -1.4, 10.4, -31.1, -0.7, 7, -33, -0.9, 4, -33.1 }, { 1.2, 14, -27.6, 1, 11.5, -29.5, 0.7, 8.9, -31.4, 0.3, 5.9, -31.8 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.2, 25.8, -4.1, -12.4, 24.4, -0.8 }, { 4.9, 23.6, -29.3, 4.9, 23.4, -31.6, 4.7, 22.6, -34.1, 5.7, 20.8, -36.1 }, { -2.1, 13.6, -29.6, -1.5, 10.8, -31.5, -0.7, 7.4, -33.2, -1, 4.4, -33.0 }, { 1.3, 13.8, -27.4, 1, 11.3, -29.3, 0.7, 8.8, -31.3, 0.4, 5.8, -31.8 } },
				{ { -12, 26.7, -13.9, -12.6, 26.1, -9.2, -12.3, 25.8, -4.1, -12.5, 24.4, -0.9 }, { 4.9, 21.5, -29.8, 4.9, 21, -32, 4.7, 20.3, -34.6, 5.5, 18.6, -36.6 }, { -2.2, 14.2, -29.9, -1.6, 11.4, -31.8, -0.8, 7.9, -33.4, -1.2, 4.9, -33.0 }, { 1.3, 13.7, -27.1, 1, 11.2, -29, 0.7, 8.7, -31.1, 0.4, 5.7, -31.8 } },
				{ { -12.1, 26.7, -13.9, -12.7, 26.1, -9.2, -12.4, 25.8, -4.1, -12.6, 24.4, -0.9 }, { 5, 18.8, -29.7, 4.9, 18.2, -31.9, 4.6, 17.5, -34.5, 5.2, 15.9, -36.6 }, { -2.3, 14.8, -30.3, -1.8, 12.1, -32.2, -1, 8.5, -33.7, -1.4, 5.6, -33.1 }, { 1.3, 13.6, -26.9, 1, 11.1, -28.7, 0.7, 8.6, -30.9, 0.4, 5.7, -31.7 } },
				{ { -12.1, 26.6, -14, -12.8, 26, -9.2, -12.4, 25.7, -4.1, -12.7, 24.4, -0.9 }, { 5.1, 16, -28.9, 4.9, 15.2, -31, 4.5, 14.7, -33.6, 5, 13.1, -35.8 }, { -2.5, 15.6, -30.6, -2, 12.9, -32.7, -1.3, 9.4, -34.1, -1.8, 6.4, -33.4 }, { 1.3, 13.6, -26.9, 1, 11, -28.6, 0.7, 8.6, -30.8, 0.4, 5.6, -31.6 } },
				{ { -12.2, 26.6, -14, -12.8, 26, -9.3, -12.5, 25.7, -4.1, -12.8, 24.3, -0.9 }, { 5.2, 13.5, -27.3, 5, 12.5, -29.4, 4.6, 12.1, -32, 4.7, 10.7, -34.3 }, { -2.7, 16.6, -30.9, -2.3, 14, -33.1, -1.6, 10.4, -34.6, -2.2, 7.5, -33.9 }, { 1.2, 13.6, -26.8, 0.9, 11, -28.6, 0.7, 8.6, -30.7, 0.4, 5.6, -31.5 } },
				{ { -12.2, 26.6, -14, -12.9, 26, -9.3, -12.6, 25.7, -4.1, -12.9, 24.3, -0.9 }, { 5.3, 11.4, -25.3, 5.1, 10.3, -27.3, 4.7, 10.1, -29.9, 4.5, 8.7, -32.3 }, { -3, 17.7, -31.1, -2.6, 15.3, -33.5, -2, 11.7, -35.1, -2.6, 8.8, -34.5 }, { 1.2, 13.7, -26.8, 0.9, 11.1, -28.6, 0.6, 8.6, -30.6, 0.4, 5.6, -31.5 } },
				{ { -12.3, 26.5, -14, -12.9, 25.9, -9.3, -12.7, 25.6, -4.1, -13, 24.3, -0.9 }, { 5.3, 9.8, -23.2, 5.1, 8.7, -25.1, 4.6, 8.5, -27.8, 4.2, 7.3, -30.2 }, { -3.2, 18.9, -31.2, -2.9, 16.7, -33.9, -2.4, 13.3, -35.7, -3.1, 10.4, -35.3 }, { 1.1, 13.7, -26.9, 0.9, 11.1, -28.6, 0.6, 8.6, -30.6, 0.4, 5.7, -31.5 } },
				{ { -12.3, 26.5, -14, -13, 25.9, -9.3, -12.7, 25.6, -4.1, -13.1, 24.2, -0.9 }, { 5.1, 8.7, -21.5, 4.8, 7.5, -23.4, 4.4, 7.3, -26.1, 3.8, 6.3, -28.5 }, { -3.5, 20.3, -31.2, -3.3, 18.4, -34.1, -2.9, 15.1, -36.2, -3.7, 12.2, -36.0 }, { 1.1, 13.8, -26.9, 0.8, 11.2, -28.6, 0.5, 8.6, -30.7, 0.4, 5.7, -31.5 } },
				{ { -12.3, 26.5, -14, -13, 25.8, -9.3, -12.8, 25.5, -4.1, -13.1, 24.2, -0.9 }, { 4.8, 7.9, -20.4, 4.5, 6.7, -22.3, 4.1, 6.6, -25, 3.4, 5.6, -27.4 }, { -3.8, 21.6, -31.1, -3.7, 20.1, -34.1, -3.4, 17.1, -36.6, -4.2, 14.2, -36.7 }, { 1, 13.9, -27, 0.8, 11.3, -28.7, 0.5, 8.7, -30.7, 0.4, 5.7, -31.5 } },
				{ { -12.4, 26.4, -14, -13.1, 25.8, -9.3, -12.9, 25.5, -4.1, -13.2, 24.1, -0.9 }, { 4.5, 7.4, -19.9, 4.2, 6.2, -21.7, 3.7, 6.1, -24.4, 3, 5.2, -26.9 }, { -4.1, 23, -30.7, -4.1, 21.9, -34, -3.8, 19.2, -36.7, -4.8, 16.3, -37.2 }, { 1, 14, -27.2, 0.8, 11.4, -28.8, 0.5, 8.8, -30.8, 0.4, 5.8, -31.4 } },
			},
		} },
	},
} :: { [string]: { [string]: { hit: { number }, free: number, frames: number, near: { [number]: { { { number } } } } } } }
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureStrikes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the attacks of every creature of CreatureData as CombatServer fights them: numbers, frames, and what the striking parts touch.
-- Dependencies: CreatureData, CreatureReach (where the parts are), Kinematics, ClingerMotion (its leap).
-- Public: CreatureStrikes.of(kind) -> { start(id) -> Attack?, touch(id, from, to, root, q0, q1, radius, scale, char) -> frame? } | nil.
--
-- char's attribute Near: studs to whom it strikes; the parts of some reach out to there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local REACH = require(script.Parent:WaitForChild("CreatureReach")) :: any

local FPS = 60
local THICK = { Clinger = 0.35, Keeper = 0.35, Stooper = 0.5, ElderMind = 0.7 } -- studs, half of what strikes
local AGAIN = { Volley = 13 } -- frames after which the next lance of a volley can wound the same person

type Frames = { hit: { number }, free: number, frames: number } -- it strikes from..to, may begin another, ends
type Line = { Vector3 } -- a row of points in the axes of the root part
type Way = { frames: { [string]: Frames }, lines: (id: string, frame: number, near: number) -> { Line }? }

local leap = CLINGER.Leap
local WAYS: { [string]: Way } = {
	Clinger = { -- all of it is the blow; the root itself flies
		frames = { Leap = { hit = { leap.Spring * FPS, leap.Land * FPS }, free = leap.Settled * FPS, frames = leap.Settled * FPS } },
		lines = function() return { { Vector3.new(0, 0, -0.9), Vector3.new(0, 0, 0.9) } } end,
	},
}

-- The large ones: from the table, seen from the middle of the root part.
local function baked(kind: string): Way
	local def, table_ = DATA.Kinds[kind], REACH[kind]
	local down = Vector3.new(0, def.float + def.root.Y / 2, 0)
	local rows: { [string]: { { near: number, at: { { Line } } } } } = {}
	for id, attack in table_ do
		rows[id] = {}
		for near, frames in attack.near do
			local at = {}
			for i, lines in frames do
				at[i] = {}
				for n, flatRow in lines do
					local line: Line = {}
					for k = 1, #flatRow, 3 do table.insert(line, Vector3.new(flatRow[k], flatRow[k + 1], flatRow[k + 2]) - down) end
					at[i][n] = line
				end
			end
			table.insert(rows[id], { near = near, at = at })
		end
	end
	return {
		frames = table_,
		lines = function(id: string, frame: number, near: number): { Line }?
			local best, least = nil, math.huge
			for _, row in rows[id] do
				local off = math.abs(row.near - near)
				if off < least then best, least = row, off end
			end
			return best and best.at[frame - table_[id].hit[1] + 1]
		end,
	}
end

local CreatureStrikes = {}
local made: { [string]: any } = {}

local function build(kind: string, id: string, f: Frames): any
	local n = DATA.Kinds[kind].attacks[id]
	local to = if id == "Stamp" then f.hit[1] + DATA.Ring.Seconds * FPS else f.hit[2] -- a stamp wounds as long as its ring runs
	local ends = math.max(f.free, to + 1)
	return {
		id = id, kind = n.kind,
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = f.hit[1] / FPS, Active = (to - f.hit[1]) / FPS, Recovery = (ends - to) / FPS,
			HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", armor = n.armor, zone = "mid", rehit = AGAIN[id] },
		clip = { len = ends, startup = f.hit[1], recovery = ends - to, marks = { HitStart = f.hit[1], HitEnd = to, Cancel = f.free } },
	}
end

-- The ring of a stamp: whoever stands where it passes, and is neither over it nor already behind it.
local function ring(kind: string, from: number, to: number, hit: number, a: Vector3, b: Vector3): number?
	local R, def = DATA.Ring, DATA.Kinds[kind]
	local feet = math.min(a.Y, b.Y) + def.float + def.root.Y / 2
	if feet > R.High + 0.4 then return nil end -- 0.4: where the capsule of someone standing begins
	local far = Vector3.new(a.X, 0, a.Z + R.Ahead).Magnitude
	local inner, outer = DATA.ringAt((from - hit) / FPS), DATA.ringAt((to - hit) / FPS)
	if from <= hit then inner = 0 end -- where the claws come down
	return if far >= inner - R.Thick and far <= outer + R.Thick then to else nil
end

function CreatureStrikes.of(kind: string): any
	local found = made[kind]
	if found then return found end
	if not DATA.Kinds[kind] then return nil end
	local way = WAYS[kind] or baked(kind)
	local thick = THICK[kind]
	local attacks: { [string]: any } = {}
	found = {
		start = function(id: string): any
			if not way.frames[id] then return nil end
			attacks[id] = attacks[id] or build(kind, id, way.frames[id])
			return attacks[id]
		end,
		-- the first frame between `from` and `to` at which a striking part meets the capsule q0 q1 (world), or nil
		touch = function(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number, _scale: number?, char: Model): number?
			local a, b = root:PointToObjectSpace(q0), root:PointToObjectSpace(q1)
			if id == "Stamp" then return ring(kind, from, to, way.frames[id].hit[1], a, b) end
			local near = (char:GetAttribute("Near") or 0) :: number
			local before: { Line }? = nil
			for frame = math.floor(from), math.floor(to) do
				local lines = way.lines(id, frame, near)
				for n, line in lines or {} do
					local tip, was = line[#line], before and before[n]
					local touched = was ~= nil and KIN.segDist(was[#was], tip, a, b) <= radius + thick -- the way its end came
					for i = 1, #line - 1 do
						if touched then break end
						touched = KIN.segDist(line[i], line[i + 1], a, b) <= radius + thick
					end
					if touched then return math.clamp(frame, from, to) end
				end
				before = lines
			end
			return nil
		end,
	}
	made[kind] = found
	return found
end

return CreatureStrikes
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureMinds', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what each creature of CreatureData does, and when: one table of functions per `mind`.
-- Dependencies: CreatureData, CreatureReach (when an attack begins to strike); CreatureService hands its World over (what a mind may do and ask); ClingerMotion (the leap players see).
-- Public: start(world); per mind think(b, now) up to ThinkHz times a second, beat(b, now) every frame, struck(b, target, attack, result), died(b), gone(b).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local REACH = require(script.Parent:WaitForChild("CreatureReach")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any

local CreatureMinds: { [string]: any } = {}
local World: any = nil

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------
-- The Clinger: scurries about, watches you, leaps onto your back, drinks, rolls away. A dodge shakes it off.
---------------------------------------------------------------------------
local LEAP = CLINGER.Leap
local Clinger = {}
local ridden: { [Model]: any } = {} -- who has one on the back: never two

-- Where on someone's back it sits.
local function backOf(char: Model): CFrame?
	local chest, hips = char:FindFirstChild("UpperTorso"), char:FindFirstChild("LowerTorso")
	if not (chest and hips and chest:IsA("BasePart") and hips:IsA("BasePart")) then return nil end
	return (CLINGER.onBack(chest.CFrame, hips.CFrame, DATA.Kinds.Clinger.own.Low))
end

local function letGo(b: any)
	local host = b.own.host
	if not host then return end
	b.own.host = nil
	if ridden[host] == b then ridden[host] = nil end
	host:SetAttribute("HeldMul", nil)
end

local function roam(b: any)
	World.carry(b, false)
	b.hum.WalkSpeed = b.def.stroll
	World.show(b, "roam")
end

-- It flies through the air rolled up, away from someone or simply down, and lies there a moment.
local function thrown(b: any, away: Vector3, studs: number, seconds: number, dazed: number)
	letGo(b)
	local from = World.origin(b)
	local spot = from.Position + away * studs
	spot = World.ground(spot) or Vector3.new(spot.X, b.home.Y, spot.Z)
	local look = if away.Magnitude > 0.1 then away else flat(from.LookVector)
	local to = CFrame.lookAt(spot, spot + (if look.Magnitude > 0.01 then look else Vector3.zAxis))
	World.show(b, "thrown", from, to, seconds)
	World.fly(b, seconds, function(t) return CLINGER.fall(from, to, t / seconds) end, function()
		if b.hum.Health <= 0 then return end
		World.carry(b, false)
		b.own.freeAt = os.clock() + dazed
		World.show(b, "dazed")
	end)
end

local function leap(b: any, aim: Vector3, now: number)
	local prey = b.prey
	World.turn(b, aim)
	b.own.nextLeap = now + LEAP.Settled + between(b.def.attacks.Leap.rest)
	World.combat("attack", b.model, "Leap")
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	local from = World.origin(b)
	World.show(b, "leaping", from)
	local to: CFrame? = nil
	World.fly(b, LEAP.Settled, function(t)
		if t < LEAP.Spring then return from end
		if not to then -- as it springs it is settled where it will land: whoever turns away or dodges now is safe
			local target = World.fair(prey)
			local back = target and backOf(prey)
			if target and back then
				to = back + flat(target.AssemblyLinearVelocity) * (LEAP.Land - LEAP.Spring)
			else
				to = from * CFrame.new(0, 0, -b.def.attacks.Leap.reach[1])
			end
			b.model:SetAttribute("To", to)
		end
		return CLINGER.leap(from, to, t)
	end, function() -- nobody there
		thrown(b, flat(World.origin(b).LookVector), 1.5, 0.3, 0.3)
	end)
end

local function ride(b: any, host: Model)
	b.flight = nil
	World.carry(b, true)
	b.own.host, ridden[host] = host, b
	b.own.sips, b.own.nextSip = 0, os.clock() + b.def.own.Hold
	host:SetAttribute("HeldMul", b.def.own.Slow)
	World.show(b, "riding")
end

function Clinger.struck(b: any, target: Model, _attack: string, result: string)
	if b.mode ~= "leaping" then return end
	local at = target:FindFirstChild("HumanoidRootPart") :: BasePart
	if result == "hit" and World.fair(target) and backOf(target) and not ridden[target] then
		ride(b, target)
	elseif result ~= "dodged" then
		local away = flat(b.root.Position - at.Position)
		local own = b.def.own
		thrown(b, if away.Magnitude > 0.1 then away.Unit else flat(at.CFrame.LookVector), own.Throw[1], own.Throw[2], own.Dazed)
	end
end

-- Every frame: on someone's back it goes where they go; in the air a blow knocks it down.
function Clinger.beat(b: any, now: number)
	local own = b.def.own
	if b.mode == "leaping" then
		if b.model:GetAttribute("CombatState") == "stunned" then
			local away = -flat(b.root.CFrame.LookVector)
			b.flight = nil
			thrown(b, if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis, own.Throw[1], own.Throw[2], own.Dazed)
		end
		return
	end
	local host = b.own.host
	if not host then return end
	local root = World.fair(host)
	local back = root and backOf(host)
	if not (root and back) then
		thrown(b, Vector3.zero, 0, 0.35, own.Dazed)
	elseif host:GetAttribute("CombatPhase") == "dash" then
		local way = flat(root.AssemblyLinearVelocity)
		thrown(b, if way.Magnitude > 1 then -way.Unit else flat(root.CFrame.LookVector), own.Throw[1], own.Throw[2], own.Dazed)
	else
		b.root.CFrame = back * b.lift
		if now >= b.own.nextSip then
			b.own.nextSip = now + own.Sip
			b.own.sips += 1
			World.combat("damage", b.model, host, own.Drink)
			b.hum.Health = math.min(b.hum.MaxHealth, b.hum.Health + own.Heal)
			if b.own.sips >= own.Sips then
				b.own.fed = true
				b.model:SetAttribute("Fed", true)
				thrown(b, -flat(root.CFrame.LookVector), 3, 0.5, 0.2)
			end
		end
	end
end

local function wander(b: any, now: number)
	local own = b.def.own
	if now < (b.own.nextDash or 0) then return end
	b.own.nextDash = now + between(own.Pause) + 0.6
	b.hum.WalkSpeed = b.def.stroll
	local at = b.root.Position
	local home = flat(b.home - at)
	local turn = if home.Magnitude > own.Roam then math.atan2(home.X, home.Z) else 2 * math.pi * math.random()
	b.hum:MoveTo(at + Vector3.new(math.sin(turn), 0, math.cos(turn)) * between(own.Dash))
end

function Clinger.think(b: any, now: number)
	local def, own = b.def, b.def.own
	if b.mode == "dazed" then
		if now < b.own.freeAt or b.model:GetAttribute("CombatState") == "stunned" then return end
		if b.own.fed then -- full: it rolls off into the dark
			b.own.fed = nil
			b.calm = true
			local _, near = World.nearest(b.root.Position, def.giveUp)
			local from = b.prey and World.fair(b.prey)
			local away = if from and near < def.giveUp then flat(b.root.Position - from.Position) else flat(b.root.CFrame.LookVector)
			World.after(b, nil)
			b.own.rollUntil = now + own.Flee / def.speed
			b.hum.WalkSpeed = def.speed
			b.hum:MoveTo(b.root.Position + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * own.Flee)
			World.show(b, "rolling")
		else
			roam(b)
		end
		return
	elseif b.mode == "rolling" then
		if now >= b.own.rollUntil then roam(b) end
		return
	elseif b.model:GetAttribute("CombatState") ~= "idle" then
		return
	end
	local prey = b.prey
	local target = prey and World.fair(prey)
	local dist = if target then (target.Position - b.root.Position).Magnitude else math.huge
	if prey and (dist > def.giveUp or b.calm) then
		World.after(b, nil)
		roam(b)
		return
	end
	if not prey then
		local seen = if b.calm then nil else World.nearest(b.root.Position, def.notice)
		if seen then
			World.after(b, seen)
			b.hum:MoveTo(b.root.Position)
			World.show(b, "alert")
		else
			wander(b, now)
		end
		return
	end
	if b.mode == "alert" then
		World.turn(b, (target :: BasePart).Position)
		if now - b.since >= own.Alert then
			b.hum.WalkSpeed = def.speed
			World.show(b, "hunt")
		end
		return
	end
	local reach = def.attacks.Leap.reach
	if ridden[prey] then -- another one has them: it waits its turn, scurrying about
		wander(b, now)
	elseif dist > reach[2] then
		b.hum.WalkSpeed = def.speed
		b.hum:MoveTo((target :: BasePart).Position)
	elseif now >= (b.own.nextLeap or 0) and dist >= reach[1] then
		leap(b, (target :: BasePart).Position, now)
	elseif dist < reach[1] then
		local off = flat(b.root.Position - (target :: BasePart).Position)
		b.hum:MoveTo(b.root.Position + (if off.Magnitude > 0.1 then off.Unit else Vector3.zAxis) * reach[1])
	else
		b.hum:MoveTo(b.root.Position)
		World.turn(b, (target :: BasePart).Position)
	end
end

function Clinger.died(b: any)
	b.flight = nil
	thrown(b, Vector3.zero, 0, 0.35, 0)
end

function Clinger.gone(b: any)
	letGo(b)
end

CreatureMinds.Clinger = Clinger

---------------------------------------------------------------------------
-- A Hunter: the large ones on their legs. It strolls about its home, watches you, comes, rouses itself and strikes, one attack after another.
-- Every attack is chosen by how far you are; it follows you with its body while it winds up, and no longer once it strikes.
---------------------------------------------------------------------------
local Hunter = {}
local PATIENT = 2.5 -- seconds it tries to come near enough for the attack it has in mind
local LOCKS = 14 -- frames before the first one that wounds from which on it no longer turns with you

local function show(b: any, mode: string)
	if b.mode ~= mode then World.show(b, mode) end
end

local function flatDistance(b: any, to: Vector3): number
	return flat(to - b.root.Position).Magnitude
end

-- One that reaches this far; not the last one again if there is another.
local function choose(b: any, dist: number): string?
	local fits: { string } = {}
	for id, attack in b.def.attacks do
		if dist >= attack.reach[1] and dist <= attack.reach[2] then table.insert(fits, id) end
	end
	if #fits == 0 then return nil end
	table.sort(fits)
	local last = table.find(fits, b.own.last)
	if last and #fits > 1 then table.remove(fits, last) end
	return fits[math.random(#fits)]
end

-- The next one it has in mind: any but the last.
local function another(b: any): string
	local ids: { string } = {}
	for id in b.def.attacks do
		if id ~= b.own.last then table.insert(ids, id) end
	end
	table.sort(ids)
	return ids[math.random(#ids)]
end

local function strike(b: any, id: string, dist: number, now: number)
	b.model:SetAttribute("Near", dist)
	World.combat("attack", b.model, id)
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	b.own.last, b.own.nextAt, b.own.plan = id, nil, nil
	b.own.aside = (b.def.attacks[id].aside or 0) * (if math.random() < 0.5 then 1 else -1)
	b.own.locksAt = now + (REACH[b.kind][id].hit[1] - LOCKS) / 60
	b.own.rest = between(b.def.attacks[id].rest)
	b.model:SetAttribute("Move", id)
	World.show(b, "strike")
end

local function stroll(b: any, now: number)
	local own, at = b.def.own, b.root.Position
	show(b, "roam")
	if b.own.goal and flatDistance(b, b.own.goal) > 2 and now < b.own.goalUntil then
		World.go(b, b.own.goal, b.def.stroll)
	elseif b.own.goal then
		b.own.goal = nil
		b.own.idleUntil = now + between(own.Pause)
		World.halt(b)
		World.keep(b)
	elseif now >= (b.own.idleUntil or 0) then
		local home = flat(b.home - at)
		-- ahead of it rather than behind: it need not turn about for every few steps
		local ahead = b.root.CFrame.LookVector
		local turn = if home.Magnitude > own.Roam then math.atan2(home.X, home.Z) else math.atan2(ahead.X, ahead.Z) + (math.random() - 0.5) * 2.4
		local far = between(own.Dash)
		b.own.goal = at + Vector3.new(math.sin(turn), 0, math.cos(turn)) * far
		b.own.goalUntil = now + 3 * far / b.def.stroll + 4
	end
end

function Hunter.think(b: any, now: number)
	local def, own, state = b.def, b.def.own, b.model:GetAttribute("CombatState")
	local prey = b.prey
	local target = prey and World.fair(prey)
	if state == "stunned" then
		show(b, "stunned")
		World.halt(b)
		World.keep(b)
		return
	elseif b.mode == "strike" then
		if state == "idle" then
			b.own.nextAt = now + b.own.rest
			World.show(b, "fight")
		elseif target and now < b.own.locksAt then
			World.halt(b)
			local to = target.Position - b.root.Position
			World.face(b, b.root.Position + CFrame.Angles(0, b.own.aside, 0) * to)
			return
		else
			World.halt(b)
			World.keep(b)
			return
		end
	elseif b.mode == "stunned" then
		World.show(b, "fight")
	end
	local dist = if target then flatDistance(b, target.Position) else math.huge
	if prey and (dist > def.giveUp or b.calm) then
		World.after(b, nil)
		b.own.goal, prey, target = nil, nil, nil
	end
	if not (prey and target) then
		local seen = if b.calm then nil else World.nearest(b.root.Position, def.notice)
		if seen then
			World.after(b, seen)
			World.halt(b)
			show(b, "alert")
		else
			stroll(b, now)
		end
		return
	end
	local off = World.face(b, target.Position)
	if b.mode == "alert" and now - b.since < own.Alert then return end
	if b.mode ~= "fight" and dist > own.Engage then
		show(b, "hunt")
		World.go(b, target.Position, def.speed)
		return
	end
	if b.mode ~= "fight" then
		World.show(b, "fight")
		b.own.nextAt = now + own.Rouse
	elseif dist > own.Engage * 1.8 then -- they got away: down again and after them
		World.show(b, "hunt")
		return
	end
	-- it has one in mind and comes as near as that needs; if that takes too long, or you are too near for it, it takes what fits
	local plan = b.own.plan or another(b)
	b.own.plan = plan
	local reach = def.attacks[plan].reach
	local ready = now >= (b.own.nextAt or 0) and math.abs(off) < 0.35
	local id: string? = nil
	if ready and dist >= reach[1] and dist <= reach[2] then
		id = plan
	elseif ready and (dist < reach[1] or now > b.own.nextAt + PATIENT) then
		id = choose(b, dist)
	end
	if id then
		World.halt(b)
		strike(b, id, dist, now)
	elseif dist > reach[2] * 0.9 then
		World.go(b, target.Position, def.speed * 0.7)
	else
		World.halt(b)
	end
end

function Hunter.died(b: any)
	World.halt(b)
	World.keep(b)
	World.show(b, "dying")
end

CreatureMinds.Hunter = Hunter

function CreatureMinds.start(world: any)
	World = world
end

return CreatureMinds
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: creatures with a body of their own (CreatureData): makes them, lets them think, carries them through a leap or a fall, takes them away.
-- Dependencies: CreatureData, CreatureVisuals, CreatureMinds, CombatServer (ServerStorage.CombatNPC, .CreatureStruck: every blow goes through it).
-- Public: start(), spawn(kind, position, { calm? }?) -> model?, clear() -> number, count() -> number; ServerStorage.SpawnCreature:Invoke(kind, position, options).
--
-- Clients work out every pose themselves (CreatureClient). For that the model carries: Kind, Mode, At (server time the mode began), From and To (CFrame,
-- places of its origin: the spot on the ground under its middle), Span (seconds between them), Seed, and an ObjectValue Prey.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local VISUALS = require(ReplicatedStorage:WaitForChild("CreatureVisuals")) :: any
local MINDS = require(script.Parent:WaitForChild("CreatureMinds")) :: any

local CFG = DATA.Service

export type Flight = { at: (seconds: number) -> CFrame, since: number, span: number, done: () -> () }
export type Beast = {
	kind: string, def: any, mind: any, model: Model, root: BasePart, hum: Humanoid, lift: CFrame,
	facing: AlignOrientation?, -- the large ones turn slowly, by this
	home: Vector3, calm: boolean, mode: string, since: number, prey: Model?, preyValue: ObjectValue,
	flight: Flight?, thinkAt: number, own: { [string]: any }, links: { RBXScriptConnection },
}

local CreatureService = {}
local beasts: { [Model]: Beast } = {}
local alive = 0
local seeds = 0
local folder: Instance? = nil

---------------------------------------------------------------------------
-- What a mind may do and ask
---------------------------------------------------------------------------
local World = {}

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

-- The ground under a point, looked for from `above` studs over it.
function World.ground(at: Vector3, above: number?): Vector3?
	local skip: { Instance } = { folder :: Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skip, player.Character) end
	end
	rays.FilterDescendantsInstances = skip
	local up = above or 4
	local hit = workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - 60, 0), rays)
	return hit and hit.Position
end

-- Someone it can hunt: a player's character that stands.
function World.fair(char: Model?): BasePart?
	if not char or not char.Parent then return nil end
	local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) or char:GetAttribute("CombatState") == "downed" then return nil end
	return root
end

function World.nearest(from: Vector3, within: number): (Model?, number)
	local best, least = nil, within
	for _, player in Players:GetPlayers() do
		local root = World.fair(player.Character)
		local far = if root then (root.Position - from).Magnitude else math.huge
		if far < least then best, least = player.Character, far end
	end
	return best, least
end

function World.combat(action: string, ...: any): any
	local hook = ServerStorage:FindFirstChild("CombatNPC")
	return if hook and hook:IsA("BindableFunction") then hook:Invoke(action, ...) else nil
end

-- The spot on the ground under it, and how it is turned.
function World.origin(b: Beast): CFrame
	return b.root.CFrame * b.lift:Inverse()
end

function World.show(b: Beast, mode: string, from: CFrame?, to: CFrame?, span: number?)
	b.mode, b.since = mode, os.clock()
	b.model:SetAttribute("From", from)
	b.model:SetAttribute("To", to)
	b.model:SetAttribute("Span", span)
	b.model:SetAttribute("At", workspace:GetServerTimeNow())
	b.model:SetAttribute("Mode", mode)
end

function World.after(b: Beast, char: Model?)
	b.prey = char
	if b.preyValue.Value ~= char then b.preyValue.Value = char end
end

function World.turn(b: Beast, to: Vector3)
	local at = b.root.Position
	local flat = Vector3.new(to.X, at.Y, to.Z)
	if (flat - at).Magnitude > 0.1 then b.root.CFrame = CFrame.lookAt(at, flat) end
end

-- Towards a spot, as fast as it is told. A large one turns first, and walks the way it looks.
function World.go(b: Beast, to: Vector3, speed: number)
	b.hum.WalkSpeed = speed
	local facing = b.facing
	if not facing then
		b.hum:MoveTo(to)
		return
	end
	local off = World.face(b, to)
	b.hum:Move(b.root.CFrame.LookVector * math.clamp(1.25 * math.cos(off), 0, 1))
end

function World.halt(b: Beast)
	if b.facing then b.hum:Move(Vector3.zero) else b.hum:MoveTo(b.root.Position) end
end

-- Turns a large one towards a spot, no faster than it can; returns the radians still to go (left is more).
function World.face(b: Beast, to: Vector3): number
	local facing, off = b.facing, b.root.CFrame:PointToObjectSpace(Vector3.new(to.X, b.root.Position.Y, to.Z))
	if off.Magnitude < 0.5 then return 0 end
	if facing then facing.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(to.X - b.root.Position.X, 0, to.Z - b.root.Position.Z)) end
	return math.atan2(-off.X, -off.Z)
end

-- It stays turned as it is.
function World.keep(b: Beast)
	if b.facing then b.facing.CFrame = b.root.CFrame.Rotation end
end

-- Out of the hands of physics: from now on it is where the service puts it. Or back again.
function World.carry(b: Beast, carried: boolean)
	b.hum.EvaluateStateMachine = not carried
	b.root.CanCollide = not carried
	b.root.Anchored = carried
	if not carried then b.root:SetNetworkOwner(nil) end
end

function World.fly(b: Beast, span: number, at: (seconds: number) -> CFrame, done: () -> ())
	World.carry(b, true)
	b.flight = { at = at, since = os.clock(), span = span, done = done }
end

---------------------------------------------------------------------------
-- One loop for all of them; it only runs while there are any
---------------------------------------------------------------------------
local beating: RBXScriptConnection? = nil

local function step()
	local now = os.clock()
	for _, b in beasts do
		if b.hum.Health > 0 and b.mind.beat then b.mind.beat(b, now) end
		local flight = b.flight
		if flight then
			local gone = now - flight.since
			b.root.CFrame = flight.at(math.min(gone, flight.span)) * b.lift
			if gone >= flight.span and b.flight == flight then
				b.flight = nil
				flight.done()
			end
		elseif now >= b.thinkAt and b.hum.Health > 0 then
			local _, near = World.nearest(b.root.Position, CFG.Far)
			b.thinkAt = now + 1 / (if near < CFG.Far then CFG.ThinkHz else CFG.FarHz)
			b.mind.think(b, now)
		end
	end
end

local function forget(model: Model)
	local b = beasts[model]
	if not b then return end
	beasts[model] = nil
	alive -= 1
	for _, link in b.links do link:Disconnect() end
	if b.mind.gone then b.mind.gone(b) end
	if alive == 0 and beating then
		beating:Disconnect()
		beating = nil
	end
end

local function turner(root: BasePart, speed: number): AlignOrientation
	local at = Instance.new("Attachment")
	at.Parent = root
	local facing = Instance.new("AlignOrientation")
	facing.Mode, facing.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, at
	facing.MaxTorque, facing.Responsiveness, facing.MaxAngularVelocity = math.huge, 12, speed
	facing.CFrame = root.CFrame.Rotation
	facing.Parent = root
	return facing
end

-- Its body for blades, seen from the middle of its root part; and how far the farthest of it is.
local function bodiesOf(def: any): ({ any }?, number)
	if not def.bodies then return nil, 0 end
	local down, list, size = Vector3.new(0, def.float + def.root.Y / 2, 0), {}, 0
	for _, body in def.bodies do
		table.insert(list, { from = body.from - down, to = body.to - down, radius = body.radius })
		size = math.max(size, (body.from - down).Magnitude, (body.to - down).Magnitude)
	end
	return list, size
end

local function build(kind: string, def: any): (Model, BasePart, Humanoid)
	local model = Instance.new("Model")
	model.Name = def.name
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "HumanoidRootPart", def.root, 1
	root.CanTouch, root.CastShadow = false, false
	root.Parent = model
	model.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth, hum.Health, hum.WalkSpeed, hum.HipHeight = def.health, def.health, def.stroll, def.float
	hum.DisplayName, hum.NameDisplayDistance, hum.HealthDisplayDistance = def.name, 40, 40
	hum.RequiresNeck, hum.BreakJointsOnDeath = false, false
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum.AutoRotate = def.turn == nil
	hum.Parent = model
	model:SetAttribute("Kind", kind)
	return model, root, hum
end

function CreatureService.spawn(kind: string, position: Vector3, options: { calm: boolean? }?): Model?
	local def = DATA.Kinds[kind]
	local mind = def and MINDS[def.mind]
	if not (def and mind and folder) or alive >= CFG.Most then return nil end
	local ground = World.ground(position, 6) or position
	local model, root, hum = build(kind, def)
	local lift = CFrame.new(0, def.float + def.root.Y / 2, 0)
	root.CFrame = CFrame.new(ground) * CFrame.Angles(0, math.random() * 2 * math.pi, 0) * lift
	local preyValue = Instance.new("ObjectValue")
	preyValue.Name = "Prey"
	preyValue.Parent = model
	seeds += 1
	model:SetAttribute("Seed", seeds)
	local ok, err = pcall(VISUALS.attach, model, def.body)
	if not ok then
		model:Destroy()
		warn("CreatureService: " .. kind .. " has no body: " .. tostring(err))
		return nil
	end
	-- until a client moves them, the meshes stand where the model was made to stand: `height` studs over the ground
	local toOrigin = lift:Inverse() * CFrame.new(0, def.height or 0, 0)
	for _, weld in model:GetDescendants() do
		if weld:IsA("Weld") and weld.Part0 == root then weld.C0 = toOrigin * weld.C0 end
	end
	local facing = if def.turn then turner(root, def.turn) else nil
	model.Parent = folder
	root:SetNetworkOwner(nil)
	local bodies, size = bodiesOf(def)
	local far = 0
	for _, attack in def.attacks do far = math.max(far, attack.reach[2]) end
	if not World.combat("register", model, { creature = kind, strikes = kind, walkSpeed = def.speed, hit = def.hit, bodies = bodies, size = size, weapon = { Creature = true, Reach = far } }) then
		model:Destroy()
		warn("CreatureService: CombatServer does not know the hook CombatNPC")
		return nil
	end
	hum.WalkSpeed = def.stroll
	local b: Beast = {
		kind = kind, def = def, mind = mind, model = model, root = root, hum = hum, lift = lift, facing = facing,
		home = ground, calm = options ~= nil and options.calm == true, mode = "roam", since = os.clock(), prey = nil, preyValue = preyValue,
		flight = nil, thinkAt = 0, own = {}, links = {},
	}
	beasts[model] = b
	alive += 1
	table.insert(b.links, hum.Died:Connect(function()
		mind.died(b)
		task.delay(CFG.Remains, function() model:Destroy() end)
	end))
	table.insert(b.links, model.AncestryChanged:Connect(function(_, parent)
		if not parent then forget(model) end
	end))
	World.show(b, "roam")
	CollectionService:AddTag(model, "Creature") -- last, so whoever listens finds it whole
	if not beating then beating = RunService.Heartbeat:Connect(step) end
	return model
end

function CreatureService.clear(): number
	local n = alive
	for model in table.clone(beasts) do model:Destroy() end
	return n
end

function CreatureService.count(): number
	return alive
end

function CreatureService.start()
	folder = workspace:FindFirstChild("Creatures") -- the animals of HuntingService live there too
	if not folder then
		local made = Instance.new("Folder")
		made.Name, made.Parent = "Creatures", workspace
		folder = made
	end
	MINDS.start(World)
	local struck = ServerStorage:WaitForChild("CreatureStruck") :: BindableEvent
	struck.Event:Connect(function(model: Model, target: Model, attack: string, result: string)
		local b = beasts[model]
		if b and b.hum.Health > 0 and b.mind.struck then b.mind.struck(b, target, attack, result) end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "SpawnCreature"
	hook.OnInvoke = CreatureService.spawn
	hook.Parent = ServerStorage
end

return CreatureService
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureServer', class = 'Script', source = [=[
-- Starts the creatures of CreatureData (CreatureService).
require(script.Parent:WaitForChild("CreatureService")).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.CreatureClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: shows every creature of CreatureData this player can see: works out its pose, places its meshes, for its distance and the quality level. Looks only.
-- Dependencies: CreatureData, CreaturePoses, CreatureMeshes, CreatureDust, QualityService, the tag Creature and the attributes CreatureService sets.
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local POSES = require(ReplicatedStorage:WaitForChild("CreaturePoses")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("CreatureDust")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local VIEW = DATA.View
local FADE = 1.2 -- seconds a dead one takes to go, at the end of its Remains

type Body = {
	model: Model, root: BasePart, hum: Humanoid, looks: any, meshes: any, state: any, own: { [string]: any }, lift: number, height: number,
	prey: Model?, waited: number, died: number?, ground: (at: Vector3, up: number) -> RaycastResult?,
}
local bodies: { [Model]: Body } = {}

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local rayAge = math.huge

-- Characters and creatures are no ground. The list is only made anew now and then.
local function refreshRays()
	local skip: { Instance } = {}
	local creatures = workspace:FindFirstChild("Creatures")
	if creatures then table.insert(skip, creatures) end
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skip, player.Character) end
	end
	rays.FilterDescendantsInstances = skip
end

local function ground(at: Vector3, up: number): RaycastResult?
	return workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - 24, 0), rays)
end

local function drop(inst: Instance)
	local body = bodies[inst :: Model]
	if not body then return end
	bodies[inst :: Model] = nil
	MESHES.drop(body.meshes)
end

local function update(body: Body, dt: number, now: number)
	local model = body.model
	local prey = model:FindFirstChild("Prey")
	local char = if prey and prey:IsA("ObjectValue") then prey.Value else nil
	body.prey = if char and char:IsA("Model") then char else nil
	local since = math.max(0, now - ((model:GetAttribute("At") or now) :: number))
	local pose, origin, shapes, dark, fade, event = body.looks.update(body, dt, since)
	if event == "Stamp" and origin then DUST.ring(origin * CFrame.new(0, -body.height, -DATA.Ring.Ahead)) end
	if shapes then MESHES.shape(body.meshes, shapes) end
	MESHES.pose(body.meshes, pose)
	if origin then MESHES.place(body.meshes, body.root, origin) end
	if dark then MESHES.tint(body.meshes, dark) end
	if fade then
		MESHES.fade(body.meshes, fade)
	elseif body.hum.Health <= 0 then
		body.died = body.died or now
		MESHES.fade(body.meshes, math.clamp((now - (body.died :: number) - DATA.Service.Remains + FADE) / FADE, 0, 1))
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or bodies[inst] then return end
	local def = DATA.Kinds[inst:GetAttribute("Kind")]
	local looks = def and POSES[inst:GetAttribute("Kind")]
	if not looks then return end
	local root = inst:WaitForChild("HumanoidRootPart", 20)
	local hum = inst:WaitForChild("Humanoid", 20)
	local skin = inst:WaitForChild(def.body, 20)
	if not (root and root:IsA("BasePart") and hum and hum:IsA("Humanoid") and skin and skin:IsA("Model")) then return end
	if bodies[inst] or not inst:IsDescendantOf(workspace) then return end
	local body: Body = {
		model = inst, root = root, hum = hum, looks = looks, meshes = MESHES.new(skin, looks.Parts, def.glow),
		state = looks.new((inst:GetAttribute("Seed") or 1) :: number), own = {}, lift = def.float + def.root.Y / 2, height = def.height or 0,
		prey = nil, waited = math.random() / VIEW.FarHz, died = nil, ground = ground,
	}
	bodies[inst] = body
	update(body, 1 / 60, workspace:GetServerTimeNow()) -- at once, however far: until then all its shapes would show
end

local function step(dt: number)
	if next(bodies) == nil then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	rayAge += dt
	if rayAge > 1 then
		rayAge = 0
		refreshRays()
	end
	local eye, now = camera.CFrame, workspace:GetServerTimeNow()
	local nearHz = VIEW.NearHz[QualityService.GetLevel()] or 240
	for _, body in bodies do
		body.waited += dt
		local at = body.root.Position
		local dist = (at - eye.Position).Magnitude
		if dist > VIEW.Far or (dist > VIEW.Behind and (at - eye.Position):Dot(eye.LookVector) < -8) then continue end
		-- a little early rather than a frame late
		if body.waited < 1 / (if dist < VIEW.Near then nearHz else VIEW.FarHz) - 0.004 then continue end
		local passed = math.min(body.waited, 0.25)
		body.waited = 0
		MESHES.choose(body.meshes, dist)
		update(body, passed, now)
	end
end

CollectionService:GetInstanceAddedSignal("Creature"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Creature"):Connect(drop)
for _, inst in CollectionService:GetTagged("Creature") do task.spawn(add, inst) end
RunService.PreAnimation:Connect(step) -- before the engine takes the bones over
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.KeeperClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: moves every FieldKeeper this player can see: the creature's pieces and the sleeper under it. Looks only.
-- Dependencies: KeeperMotion (the motion), KeeperRig (the bones), CreatureMeshes (its meshes), CharacterLayers (holds the sleeper), QualityService, ElysiumTheme, AnimConfig (sounds),
--   the tag KeeperBody on the creature's model inside the sleeper's rig (CreatureVisuals.attach: skinned meshes in up to three details), the rig's attribute KeeperState, CombatRemote "Swing", "SwingCancel", "Hit", "React".
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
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
type Body = {
	model: Model, rig: Model, root: BasePart, chest: BasePart, rest: CFrame, state: any,
	meshes: any, joints: { [string]: Motor6D },
	puppet: any, legs: number, waited: number, swing: Swing?, hurt: boolean, sound: Sound?, rim: PointLight?,
}

local bodies: { [Model]: Body } = {}
local byRig: { [Model]: Body } = {}

---------------------------------------------------------------------------
-- Finding a body
---------------------------------------------------------------------------
local function drop(model: Model)
	local body = bodies[model]
	if not body then return end
	bodies[model] = nil
	if byRig[body.rig] == body then byRig[body.rig] = nil end
	MESHES.drop(body.meshes)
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
		state = MOTION.new(RIG.Parts), meshes = MESHES.new(model, RIG.Parts), joints = {},
		puppet = { angles = {}, drop = 0, legs = 1, seen = 0 }, legs = 1, waited = 0, swing = nil, hurt = false, sound = nil, rim = nil,
	}
	for key, j in ANIM.Joints do
		local part = rig:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and joint:IsA("Motor6D") then body.joints[key] = joint end
	end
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
local function rim(body: Body, power: number, trunk: CFrame?)
	local light = body.rim
	if power < CFG.Rim.From or QualityService.GetLevel() == 0 or not trunk then
		if light and light.Parent then light.Parent:Destroy() end
		body.rim = nil
		return
	end
	if not light then
		local at = Instance.new("Attachment")
		at.Name = "KeeperRim"
		at.Parent = body.root
		light = Instance.new("PointLight")
		light.Color, light.Range, light.Shadows = CFG.Rim.Color, CFG.Rim.Range, false
		light.Parent = at
		body.rim = light
	end
	local pivot = RIG.Parts.Trunk.pivot
	;((light :: PointLight).Parent :: Attachment).CFrame = CFrame.new(pivot) * trunk * CFrame.new(CFG.Rim.At - pivot);
	(light :: PointLight).Brightness = CFG.Rim.Brightness * power
end

-- Only while it lets go: the meshes turn dark, then go.
local function show(body: Body, dark: number, fade: number, trunk: CFrame?)
	MESHES.tint(body.meshes, dark)
	MESHES.fade(body.meshes, fade)
	local power = dark * (1 - fade)
	if power > 0 or body.rim then rim(body, power, trunk) end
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
	MESHES.pose(body.meshes, pose)

	-- the sleeper: its legs are its own while it is walked about
	local v = root.AssemblyLinearVelocity
	local walking = mode == "fighting" and math.clamp(math.sqrt(v.X * v.X + v.Z * v.Z) / CFG.Walk, 0, 1) or 0
	body.legs += (1 - walking - body.legs) * (1 - math.exp(-10 * dt))
	local puppet = body.puppet
	puppet.angles, puppet.drop, puppet.legs = s, s.drop, body.legs
	if now - puppet.seen > CFG.Unseen then
		for key, joint in body.joints do joint.Transform = LAYERS.hold(puppet, key, joint, CFrame.identity) end
	end
	show(body, s.dark, s.fade, pose.Trunk)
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
		MESHES.choose(body.meshes, dist)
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
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
]=], [=[
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
local STRIKES = require(ServerScriptService:WaitForChild("CreatureStrikes")) -- [ElysiumCreatures]
-- what became of a creature's blow: Fire(creature, target, attack, "hit" | "blocked" | "parried" | "dodged") (CreatureService listens)
local struck = ServerStorage:FindFirstChild("CreatureStruck") or Instance.new("BindableEvent")
struck.Name = "CreatureStruck"
struck.Parent = ServerStorage
]=] }, { [=[
	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
]=], [=[
	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
	char:GetAttributeChangedSignal("HeldMul"):Connect(function() updateSpeed(f) end) -- [ElysiumCreatures]
]=] }, { [=[
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
]=], [=[
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
		speed *= f.char:GetAttribute("HeldMul") or 1 -- [ElysiumCreatures] something sits on its back
]=] }, { [=[
		send("Dodged", target.char, attacker.char)
]=], [=[
		send("Dodged", target.char, attacker.char)
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end
]=] }, { [=[
			end
			return
]=], [=[
			end
			if a.creature then struck:Fire(attacker.char, target.char, a.creature, "parried") end
			return
]=] }, { [=[
		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block)
]=], [=[
		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block)
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "blocked") end
]=] }, { [=[
		{ kind = kind, reaction = reaction, stop = stop, charge = a.charge or 0 })
]=], [=[
		{ kind = kind, reaction = reaction, stop = stop, charge = a.charge or 0 })
	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end
]=] }, { [=[

local function sweep(f, a, f0, f1, t)
]=], [=[

-- [ElysiumCreatures] how near the line p0 p1 comes to a fighter; 0 or less: it touches. One with several bodies (`bodies`) turns with its root.
local function gapTo(target, pos, p0, p1)
	local bodies = target.hitBodies
	if not bodies then
		local q0, q1, radius = capsuleOf(target, pos)
		return KIN.segDist(p0, p1, q0, q1) - radius
	end
	local cf, least = target.root.CFrame.Rotation + pos, math.huge
	for _, body in ipairs(bodies) do
		least = math.min(least, KIN.segDist(p0, p1, cf * body.from, cf * body.to) - body.radius)
	end
	return least
end

local function sweep(f, a, f0, f1, t)
]=] }, { [=[
				and (target.root.Position - rootCF.Position).Magnitude <= reach + 6 then
]=], [=[
				and (target.root.Position - rootCF.Position).Magnitude <= reach + 6 + (target.size or 0) then
]=] }, { [=[
			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
]=], [=[
			local fr = a.strikes.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale, f.char)
]=] }, { [=[
			local q0, q1, radius = capsuleOf(target, rewind > 0.001 and posAt(target, t - rewind) or target.root.Position)
			local d = KIN.segDist(wb, wt, q0, q1)
			if d > radius and prevTip then d = KIN.segDist(prevTip, wt, q0, q1) end -- the path of the point between samples
			if d <= radius then
]=], [=[
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			local gap = gapTo(target, pos, wb, wt)
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) end -- the path of the point between samples
			if gap <= 0 then
]=] }, { [=[
-- [ElysiumKeeper] the FieldKeeper: its own three attacks (KeeperAttacks), then the same steps as every other
]=], [=[
-- [ElysiumKeeper] [ElysiumCreatures] a creature's own attacks (KeeperAttacks, CreatureStrikes), then the same steps as every other
]=] }, { [=[
	local c = TENDRILS.start(kind, f.lastCreatureMove)
]=], [=[
	local strikes = f.strikes or TENDRILS
	local c = strikes.start(kind, f.lastCreatureMove)
	if not c then return false end
]=] }, { [=[
	f.atk = { creature = c.id, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = WEAPONS[f.weapon],
]=], [=[
	f.atk = { creature = c.id, strikes = strikes, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = f.customWeapon or WEAPONS[f.weapon],
]=] }, { [=[
	end
	if f.customWeapon then return simpleAttack(f, kind) end
]=], [=[
	end
	if f.strikes then return creatureAttack(f, kind) end -- [ElysiumCreatures]
	if f.customWeapon then return simpleAttack(f, kind) end
]=] }, { [=[
--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n }) -> true
]=], [=[
--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n, strikes = kind, hit = body }) -> true
--     (strikes: a kind of CreatureData; "attack" then takes the name of one of its attacks. hit: as for SpawnDummy; instead of it, for a large
--     creature, bodies = { { from, to, radius } }: capsules in the axes of its root, and size = studs from the root to the farthest of them)
]=] }, { [=[
				f.scale = okS and s or 1
]=], [=[
				f.scale = okS and s or 1
			end
			if opts.strikes then -- [ElysiumCreatures] a creature of CreatureData: its attacks by name
				f.strikes = STRIKES.of(opts.strikes)
				f.hitBody, f.unhurt, f.noKnockdown = opts.hit, true, true
				f.hitBodies, f.size = opts.bodies, opts.size
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
	if not (char and char.Parent and info) then return end
]=], [=[
	if not (char and char.Parent and info) or info.creature then return end -- [ElysiumCreatures] creatures move by KeeperClient and CreatureClient
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[

-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
]=], [=[

-- [ElysiumCreatures] every creature of CreatureData, hostile or calm
local function creatureEntities()
	local list = {}
	local data = ReplicatedStorage:FindFirstChild("CreatureData")
	if not (data and ServerStorage:FindFirstChild("SpawnCreature")) then return list end
	local DATA = require(data)
	for _, kind in ipairs(DATA.Order) do
		local def = DATA.Kinds[kind]
		table.insert(list, { id = "creature:" .. kind, name = def.name, desc = "Hostile. " .. def.desc })
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
	return list
end
-- [ElysiumCreatures] end
-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
]=] }, { [=[
	local list = table.clone(ENTITIES)
]=], [=[
	local list = table.clone(ENTITIES)
	for _, e in ipairs(creatureEntities()) do table.insert(list, e) end -- [ElysiumCreatures]
]=] }, { [=[

handlers.SpawnEntity = function(player, opts)
]=], [=[

-- [ElysiumCreatures] id: "creature:Clinger" or "creature:Clinger:calm"
local function spawnCreatures(player, id, n)
	local hook = ServerStorage:FindFirstChild("SpawnCreature")
	if not hook then return { ok = false, msg = "The creatures are not installed." } end
	local parts = string.split(id, ":")
	local made = 0
	for i = 1, n do
		local pos = spotFor(player, i, n, 12)
		if not pos then return { ok = false, msg = "You have no character." } end
		local ok, model = pcall(function() return hook:Invoke(parts[2], pos + Vector3.new(0, 3, 0), { calm = parts[3] == "calm" }) end)
		if ok and model then
			mark(model, player)
			made += 1
		elseif not ok then
			warn("Admin spawn:", model)
		end
	end
	if made == 0 then return { ok = false, msg = "Nothing spawned: there are too many already, or its body is not in the game (see the output)." } end
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "creature" or "creatures") }
end
-- [ElysiumCreatures] end

handlers.SpawnEntity = function(player, opts)
]=] }, { [=[
	local n = count(opts.count)
	if kind == "horse" then
]=], [=[
	local n = count(opts.count)
	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
	if kind == "horse" then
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
local backup = ServerStorage:FindFirstChild("CreatureLifeInstallBackup") or Instance.new("Folder")
backup.Name = "CreatureLifeInstallBackup"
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
local rv = ServerStorage:FindFirstChild("CreatureLifeInstallReport") or Instance.new("StringValue")
rv.Name = "CreatureLifeInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[CreatureLifeInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

