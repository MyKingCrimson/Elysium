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
-- Public: CreatureData.Kinds[kind], CreatureData.Order, CreatureData.Service, CreatureData.View.

export type Attack = {
	kind: string, -- "light" | "heavy": how much of it a guard and a parry take, as with every weapon
	damage: number, poise: number, knockback: number?, stun: number?,
	reach: { number }, -- studs from its middle at which it chooses this one: from, to
	rest: { number }, -- seconds before its next attack: least, most
}
export type Kind = {
	name: string, desc: string, -- what players may read about it
	mind: string, -- CreatureMinds
	body: string, -- the template in ReplicatedStorage.Creatures
	health: number, speed: number, stroll: number, -- studs a second when it hunts and when it does not
	notice: number, giveUp: number, -- studs
	root: Vector3, float: number, -- its HumanoidRootPart, and how far the underside of that hangs over the ground
	hit: { radius: number, below: number, above: number, back: number }, -- its body for blades, studs from the middle of the root
	attacks: { [string]: Attack },
	own: { [string]: any }, -- what only its mind reads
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
} :: { [string]: Kind }
CreatureData.Order = { "Clinger" }

return CreatureData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreatureMeshes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the skinned meshes of one creature on this client: which of its shapes and details show, their bones, tint and fade. They may stream in later, or go.
-- Dependencies: QualityService. Meshes as roblox/install/install_creatures.lua files them (attributes Detail, Shape, Rest; the model's MidFrom, FarFrom).
-- Public: new(model, known) -> view; choose(view, dist); pose(view, pose); place(view, root, origin); shape(view, { [shape]: true }?); tint(view, dark); fade(view, fade); drop(view).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	-- the lighter meshes come this much nearer on the lower quality levels; and a body changes back only when it is this much closer again
	Detail = { [0] = 0.5, [1] = 0.75, [2] = 1, [3] = 1 }, Keep = 0.9,
}
local DETAILS = { "Near", "Mid", "Far" }

type Look = { inst: BasePart | SurfaceAppearance, color: Color3 }
export type Set = { bones: { [string]: { Bone } }, pieces: { BasePart } }
export type Shape = { sets: { [string]: Set }, detail: string }
export type View = {
	model: Model, known: { [string]: any }, shapes: { [string]: Shape }, on: { [string]: boolean }?,
	tints: { Look }, dark: number, faded: number, links: { RBXScriptConnection },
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
		table.insert(view.tints, { inst = inst, color = inst.Color })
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

-- known: the names of the bones that will be moved.
function CreatureMeshes.new(model: Model, known: { [string]: any }): View
	local view: View = { model = model, known = known, shapes = {}, on = nil, tints = {}, dark = 0, faded = 0, links = {} }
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
	for _, look in view.tints do (look.inst :: any).Color = look.color:Lerp(Color3.new(), dark) end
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
-- Public: CreaturePoses[mind] = { Parts, new(seed) -> state, update(body, dt, since) -> pose, origin?, shapes? }.
--
-- body (CreatureClient): model, root, state, own (a free table), prey (character?), ground(at, up) -> RaycastResult?. since: seconds since its mode began, by the server's clock.
-- origin: where the point is that the model was made about; shapes: which of its shapes show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local CLINGER_RIG = require(ReplicatedStorage:WaitForChild("ClingerRig")) :: any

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

return CreaturePoses
]=] })
table.insert(NEW, { path = 'ServerScriptService.CreatureStrikes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the attacks of every creature of CreatureData as CombatServer fights them: numbers, frames, and what the striking parts touch.
-- Dependencies: CreatureData, Kinematics, the creatures' motion modules (the frames players see).
-- Public: CreatureStrikes.of(kind) -> { start(id) -> Attack?, touch(id, from, to, root, q0, q1, radius, scale?) -> frame? } | nil.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any

local FPS = 60
local SAMPLE = 0.5 -- frames between two looks at the striking parts

type Frames = { hit: { number }, free: number, frames: number } -- it strikes from..to, may turn and walk again, ends
type Way = {
	frames: { [string]: Frames },
	thick: number, -- studs, half of what strikes
	lines: (id: string, frame: number) -> { { Vector3 } }, -- the striking parts at a frame, each a row of points in the axes of the root
}

local leap = CLINGER.Leap
local WAYS: { [string]: Way } = {
	Clinger = { -- all of it is the blow; the root itself flies
		frames = { Leap = { hit = { leap.Spring * FPS, leap.Land * FPS }, free = leap.Settled * FPS, frames = leap.Settled * FPS } },
		thick = 0.35,
		lines = function() return { { Vector3.new(0, 0, -0.9), Vector3.new(0, 0, 0.9) } } end,
	},
}

local CreatureStrikes = {}
local made: { [string]: any } = {}

local function build(kind: string, id: string): any
	local n, f = DATA.Kinds[kind].attacks[id], WAYS[kind].frames[id]
	return {
		id = id, kind = n.kind,
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = f.hit[1] / FPS, Active = (f.hit[2] - f.hit[1]) / FPS, Recovery = (f.frames - f.hit[2]) / FPS,
			HyperArmor = false, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", zone = "mid" },
		clip = { len = f.frames, startup = f.hit[1], recovery = f.frames - f.hit[2],
			marks = { HitStart = f.hit[1], HitEnd = f.hit[2], Cancel = f.free } },
	}
end

function CreatureStrikes.of(kind: string): any
	local way = WAYS[kind]
	if not (way and DATA.Kinds[kind]) then return nil end
	local found = made[kind]
	if found then return found end
	local attacks: { [string]: any } = {}
	found = {
		start = function(id: string): any
			if not way.frames[id] then return nil end
			attacks[id] = attacks[id] or build(kind, id)
			return attacks[id]
		end,
		-- the first frame between `from` and `to` at which a striking part meets the capsule q0 q1 (world), or nil
		touch = function(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number): number?
			local a, b = root:PointToObjectSpace(q0), root:PointToObjectSpace(q1)
			for sample = math.floor(from / SAMPLE), math.floor(to / SAMPLE) do
				for _, line in way.lines(id, sample * SAMPLE) do
					for i = 1, #line - 1 do
						if KIN.segDist(line[i], line[i + 1], a, b) <= radius + way.thick then return math.clamp(sample * SAMPLE, from, to) end
					end
				end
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
-- Dependencies: CreatureData; CreatureService hands its World over (what a mind may do and ask); ClingerMotion (the leap players see).
-- Public: start(world); per mind think(b, now) up to ThinkHz times a second, beat(b, now) every frame, struck(b, target, attack, result), died(b), gone(b).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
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
	model.Parent = folder
	root:SetNetworkOwner(nil)
	if not World.combat("register", model, { creature = kind, strikes = kind, walkSpeed = def.speed, hit = def.hit, weapon = { Creature = true, Reach = def.root.Z } }) then
		model:Destroy()
		warn("CreatureService: CombatServer does not know the hook CombatNPC")
		return nil
	end
	hum.WalkSpeed = def.stroll
	local b: Beast = {
		kind = kind, def = def, mind = mind, model = model, root = root, hum = hum, lift = lift,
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
-- Dependencies: CreatureData, CreaturePoses, CreatureMeshes, QualityService, the tag Creature and the attributes CreatureService sets.
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local POSES = require(ReplicatedStorage:WaitForChild("CreaturePoses")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local VIEW = DATA.View
local FADE = 1.2 -- seconds a dead one takes to go, at the end of its Remains

type Body = {
	model: Model, root: BasePart, hum: Humanoid, looks: any, meshes: any, state: any, own: { [string]: any }, lift: number,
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
	return workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - 4, 0), rays)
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
	local pose, origin, shapes = body.looks.update(body, dt, since)
	if shapes then MESHES.shape(body.meshes, shapes) end
	MESHES.pose(body.meshes, pose)
	if origin then MESHES.place(body.meshes, body.root, origin) end
	if body.hum.Health <= 0 then
		body.died = body.died or now
		MESHES.fade(body.meshes, math.clamp((now - (body.died :: number) - DATA.Service.Remains + FADE) / FADE, 0, 1))
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or bodies[inst] then return end
	local def = DATA.Kinds[inst:GetAttribute("Kind")]
	local looks = def and POSES[def.mind]
	if not looks then return end
	local root = inst:WaitForChild("HumanoidRootPart", 20)
	local hum = inst:WaitForChild("Humanoid", 20)
	local skin = inst:WaitForChild(def.body, 20)
	if not (root and root:IsA("BasePart") and hum and hum:IsA("Humanoid") and skin and skin:IsA("Model")) then return end
	if bodies[inst] or not inst:IsDescendantOf(workspace) then return end
	local body: Body = {
		model = inst, root = root, hum = hum, looks = looks, meshes = MESHES.new(skin, looks.Parts),
		state = looks.new((inst:GetAttribute("Seed") or 1) :: number), own = {}, lift = def.float + def.root.Y / 2,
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
			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
]=], [=[
			local fr = a.strikes.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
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
--     (strikes: a kind of CreatureData; "attack" then takes the name of one of its attacks. hit: as for SpawnDummy)
]=] }, { [=[
				f.scale = okS and s or 1
]=], [=[
				f.scale = okS and s or 1
			end
			if opts.strikes then -- [ElysiumCreatures] a creature of CreatureData: its attacks by name
				f.strikes = STRIKES.of(opts.strikes)
				f.hitBody, f.unhurt, f.noKnockdown = opts.hit, true, true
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

