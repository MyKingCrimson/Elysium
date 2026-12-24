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
