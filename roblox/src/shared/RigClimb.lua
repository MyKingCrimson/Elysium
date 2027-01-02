--!strict
-- Purpose: how a body climbs a ship's shrouds: up the steps inside a high bulwark, swings round the ropes from there or from the deck, goes up rung by rung, keeps a lookout at the masthead, slides down the ropes. Pure maths, no instances; everything in ship space.
-- Dependencies: none. Whoever moves the body places the root by `Shape`, poses it and plants hands and feet with WeaponAnims.armTo / legTo.
-- Public: RigClimb.ladder(fore, aft, top, more?) -> Ladder; .rungs(ladder) -> { { Vector3 } } (both ends of each); .new(ladder, from, yaw, way?) -> State; .step(s, dt, ask) -> Shape; .show(ladder, at, v, slide, look) -> Shape; .ladders(hullId) -> { Ladder }; .near(hullId, at) -> boolean (the server's check); .CFG

local RigClimb = {}

RigClimb.CFG = {
	Rung = 1.35, -- studs between two ratlines
	Up = 4.8, UpFast = 6.2, Down = 5.4, Gain = 5, -- studs/s along the ropes, and how quickly the body gets there (per second)
	Slide = 30, SlidePull = 34, SlideBrake = 62, -- studs/s, studs/s2: letting go, and catching oneself before the rail
	SwingSeconds = 0.66, OffSeconds = 0.56, -- round the shrouds from the deck, and back
	First = 2.7, Last = 5.4, -- the body's middle over the foot of a bulwark's steps, and under the top of the ropes at the highest place
	Out = 1.22, OutSlide = 1.62, Lift = 0.55, -- studs from the ropes to the middle of the body, and how much taller it stands than its rungs
	Beside = 1.5, -- wide ropes are climbed between the one swung in by and the middle one, a hand round each; narrower than this they are climbed in the middle, a hand round each outer one. (A set that says so itself keeps that many studs from the rope it was entered by.)
	Reach = 1.45, Near = 0.3, Best = 0.9, -- a rope this far beside the body is held, the one nearest to Best; else the rung
	FootShare = 0.5, -- of every rung's height: a foot steps up first, then the hand across; never two at once
	Push = 0.75, -- how much of the way up the legs give while a foot steps (the rest is a small sink while the hand reaches)
	Hand = 0.62, Foot = 0.42, -- half the width between the hands and between the feet, where the ropes leave room
	WallHalf = 0.45, WallOver = 0.6, WallIn = 0.3, -- steps inside a bulwark: half their width, how far the body's middle comes over the rail, seconds from the deck onto them
	Slack = 14, -- studs the server allows between a climber and the ropes
	Turn = math.rad(50), -- how far the lookout opens away from the ropes
}
local C = RigClimb.CFG

export type Ladder = { foot: Vector3, top: Vector3, long: number, half: number, up: Vector3, along: Vector3, out: Vector3, right: Vector3, side: number, entry: number, gate: number, lift: number, first: number, last: number, wall: Ladder?, taper: number, middle: boolean, rung: number, strung: boolean, beside: number }
export type State = {
	ladder: Ladder, main: Ladder, enter: CFrame?, mode: string, t: number, s: number, v: number, from: Vector3, yaw: number, way: Vector3,
	look: number, slide: number, sway: number, swayV: number, brake: number, aft: number, done: boolean, down: boolean?,
}
-- over: stop on top of the bulwark (mode "top", done) instead of going round to the ropes;
-- climb: -1..1; fast; slide: let go and glide down; look: keep a lookout (only at rest); roll: how far the ropes lean out over the water (radians, + away from the ship)
export type Ask = { climb: number, fast: boolean?, slide: boolean?, look: boolean?, off: boolean?, roll: number?, over: boolean? }
export type Shape = {
	root: CFrame, pose: { [string]: { number } }, handR: Vector3, handL: Vector3, footR: Vector3, footL: Vector3,
	onHandR: number, onHandL: number, onFootR: number, onFootL: number, done: boolean, mode: string,
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- What else there is to know about a set of ropes, besides where they are.
-- cap: highest place of the body's middle, where a yard or a platform is in the way; wall: the inside of a bulwark too high to step over, its foot on the deck and its upper edge { x, y, x, y } (starboard);
-- entry: 1 = round the last rope, from aft of it, -1 = round the first, from ahead of it; through: round the first rope from aft of it, in between the ropes, where something stands beside them;
-- lift: studs the body goes higher over the rail; middle: the slide keeps away from the last rope; strung: the model has every ratline, one each Rung of height; above: rungs the climb begins higher, where something stands at the foot; beside: for CFG.Beside, where something stands close to that side of the ropes
export type More = { cap: number?, wall: { number }?, entry: number?, through: boolean?, lift: number?, middle: boolean?, strung: boolean?, above: number?, beside: number? }

-- fore, aft: where the first and the last rope of the set are made fast; top: where they meet
function RigClimb.ladder(fore: Vector3, aft: Vector3, top: Vector3, more: More?): Ladder
	local m: More = more or {}
	local cap, wall = m.cap, m.wall
	local foot = (fore + aft) * 0.5
	local up = (top - foot).Unit
	local along = aft - fore
	along = (along - up * along:Dot(up)).Unit
	local side, e = if foot.X < 0 then -1 else 1, m.entry or 1
	local out = up:Cross(along)
	if out.X * side < 0 then out = -out end
	local long = (top - foot).Magnitude
	local most = math.min(long - C.Last, cap or math.huge)
	local half = (aft - fore).Magnitude * 0.5
	local rung = if m.strung then C.Rung * long / (top.Y - fore.Y) else C.Rung
	local low = (2 + (m.above or 0)) * rung
	local l: Ladder = { foot = foot, top = top, long = long, half = half, up = up, along = along, out = out, right = up:Cross(out), side = side, entry = e, gate = if m.through then -half else half * e, lift = m.lift or 0, middle = m.middle == true, rung = rung, strung = m.strung == true, beside = m.beside or C.Beside,
		first = low, last = low + math.floor((most - low) / rung) * rung, wall = nil, taper = 1 }
	if wall then
		local z = (foot + along * l.gate).Z + 1.6 * e
		local low, high = Vector3.new(side * wall[1], wall[2], z), Vector3.new(side * wall[3], wall[4], z)
		local rise = (high - low).Magnitude
		local way = (high - low).Unit
		local inboard = way:Cross(Vector3.zAxis)
		if inboard.X * side > 0 then inboard = -inboard end
		l.wall = { foot = low, top = high, long = rise, half = C.WallHalf, up = way, along = Vector3.zAxis, out = inboard, right = way:Cross(inboard), side = side, entry = e, gate = 0, lift = 0, middle = false, rung = C.Rung, strung = false, beside = 0,
			first = C.First, last = math.max(rise + C.WallOver, C.First + 0.2), wall = nil, taper = 0 }
	end
	return l
end

-- way: studs/s the body still has over the deck when it takes hold
function RigClimb.new(l: Ladder, from: Vector3, yaw: number, way: Vector3?): State
	local on = l.wall or l
	return { ladder = on, main = l, enter = if l.wall then CFrame.new(from) * CFrame.Angles(0, yaw, 0) else nil, mode = if l.wall then "wall" else "on", t = 0, s = on.first, v = 0, from = from, yaw = yaw,
		way = way or Vector3.zero, look = 0, slide = 0, sway = 0, swayV = 0, brake = 0, aft = 0, done = false }
end

-- a place on the ropes: s studs up, x to the climber's right, out from them
local function spot(l: Ladder, right: Vector3, s: number, x: number, out: number): Vector3
	return l.foot + l.up * s + right * x + l.out * out
end
local function room(l: Ladder, s: number): number
	return l.half * (1 - l.taper * s / l.long)
end

-- how far beside the middle of the ropes the body keeps, along the ship
local function beside(l: Ladder, s: number): number
	if l.taper == 0 then return 0 end
	local r = room(l, s)
	if l.beside ~= C.Beside then return math.sign(l.gate) * math.max(0, r - l.beside) end
	return math.sign(l.gate) * r * 0.5 * smooth((r - C.Beside * 0.75) / (C.Beside * 0.35))
end

-- One hand or foot on its rungs. h: how many rungs up the body is; odd: 0 or 1, in which of two rungs it moves; lead: rungs over the body's middle where it arrives.
-- Returns the rung it leaves (or stands on), the one it goes to, and how far it is on its way.
local function limb(h: number, odd: number, lead: number, from: number, till: number): (number, number, number)
	local n = math.floor(h + 1e-6)
	if n % 2 ~= odd then return n - 1 + lead, n - 1 + lead, 1 end
	return n - 2 + lead, n + lead, math.clamp((h - n - from) / (till - from), 0, 1)
end

local POSE = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

local function climbing(s: State, ask: Ask): Shape
	local l = s.ladder
	local right = l.right -- facing the ropes from outside, or a bulwark from inside
	local h = s.s / l.rung
	local wave = -math.sin(h * math.pi) -- the weight: over the left foot while the right one steps
	local on = 1 - s.slide
	local look = s.look
	local moving = math.clamp(math.abs(s.v) / 4, 0, 1) * on
	local up = s.s + C.Lift + C.Push * l.rung / (2 * math.pi) * math.sin(2 * math.pi * (h - C.FootShare * 0.6)) * on -- each step is a push of the legs, then the body sinks a little into the arms
	local half = room(l, s.s)
	local aft = s.aft * half * 0.5 * -l.side -- sliding: between the middle rope and the last
	local out = mix(C.Out, C.OutSlide + 0.3 * s.brake, s.slide) + s.sway * (1 - 0.6 * look) - 0.3 * look
	local open = l.side * look -- the lookout opens towards the bow: to the right on starboard, to the left on port
	local x = aft + 0.16 * wave * on * (1 - look) + 0.3 * open
	local middle = spot(l, right, up - 0.25 * s.brake * s.slide, x, out) + l.along * beside(l, up)
	-- the body: back a little away from the ropes, hips and shoulders against each other
	local back = -l.out
	local face = CFrame.fromMatrix(middle, right, l.up, -back)
	local lean = mix(0.02 - 0.5 * s.sway, 0.2 + 0.22 * s.brake, s.slide) -- hanging out, the hips fall away from the ropes and the arms stretch; leaning in, the chest comes to them
	local root = face * CFrame.Angles(lean, 0, -0.16 * open) * CFrame.Angles(0, -open * C.Turn, 0) * CFrame.Angles(0, 0, -0.07 * wave * moving)
	local pose: { [string]: { number } } = {}
	for _, k in POSE do pose[k] = { 0, 0, 0 } end
	pose.R = { 0, 7 * wave * moving, 4 * wave * moving }
	pose.W = { mix(-8, -14 - 8 * s.brake, s.slide) - 4 * look, -11 * wave * moving - 20 * open, 5 * wave * moving }
	pose.N = { mix(if s.v < -1 then -16 else 20 * (1 - look), -24, s.slide) - 6 * look, 20 * l.side * s.slide - 34 * open, 0 }
	pose.RS, pose.LS = { 50, 0, 30 }, { 50, 0, -30 }
	pose.RE, pose.LE = { 70, 0, 0 }, { 70, 0, 0 }
	pose.RH, pose.LH, pose.RK, pose.LK = { 50, 0, 8 }, { 50, 0, -8 }, { -70, 0, 0 }, { -70, 0, 0 }
	pose.RA, pose.LA = { -8, 0, 0 }, { -8, 0, 0 }
	local free, hold = if l.side > 0 then "R" else "L", if l.side > 0 then "L" else "R"
	if look > 0 then -- one hand over the eyes, the other arm hooked through the ropes, both feet on their rungs
		local function to(k: string, a: number, b: number, c: number)
			local p = pose[k]
			pose[k] = { mix(p[1], a, look), mix(p[2], b, look), mix(p[3], c, look) }
		end
		to(free .. "S", 70, 0, 62 * l.side)
		to(free .. "E", 122, 0, 0)
		to(hold .. "S", 50, 0, -50 * l.side)
	end
	-- hands and feet
	local near = math.sign(l.gate) * math.sign(right:Dot(l.along)) -- the side of the rope one swung in by
	local function wide(rung: number, sg: number, hand: boolean): Vector3
		local s1 = math.max(0, rung * l.rung)
		if l.taper == 0 then s1 = math.min(s1, l.long + 0.12) end -- (over a bulwark there is nothing to hold but its edge)
		local r, aside = room(l, s1), beside(l, s1)
		local side = if near == sg or near == 0 then r - math.abs(aside) else r + math.abs(aside)
		local w = math.min(if hand then C.Hand else C.Foot, math.max(r, 0.12))
		if hand then
			local best = math.huge
			local middle = if near == sg or near == 0 then -math.abs(aside) else math.abs(aside) -- the middle rope, as seen from the body
			for _, x in { side, middle } do
				if x <= C.Reach and x >= C.Near and math.abs(x - C.Best) < best then best, w = math.abs(x - C.Best), x end
			end
			if best == math.huge and side <= C.Reach then w = math.max(side, 0.1) end
		end
		return spot(l, right, s1, sg * w, 0) + l.along * aside
	end
	local function grip(hand: boolean, sg: number, odd: number, glide: number): Vector3
		local a, b, k = limb(h, odd, if hand then 3 else 0, if hand then C.FootShare else 0.02, if hand then 0.98 else C.FootShare)
		local held = wide(a, sg, hand):Lerp(wide(b, sg, hand), smooth(k)) + l.out * ((if hand then 0.06 else 0.1) + (if hand then 0.14 else 0.42) * math.sin(math.pi * k)) -- (a hand stays near the rope: drawn back it would fold the arm up against the shoulder)
		if s.slide <= 0 then return held end
		local s1 = s.s + glide
		if l.taper == 0 then s1 = math.min(s1, l.long + 0.12) end
		local w = math.clamp(room(l, s1) * 0.5, 0.14, 1.2)
		return held:Lerp(spot(l, right, s1, sg * w + (s.aft * room(l, s1) * 0.5 * -l.side), 0.1) + l.along * beside(l, s1), s.slide)
	end
	local brow = (root * CFrame.new(0.72 * l.side, 1.72, -0.78)).Position -- the edge of the hand over the eyes
	local handR, handL = grip(true, 1, 1, 2.5 + 0.5 * s.brake), grip(true, -1, 0, 1.95 + 0.5 * s.brake)
	local hook = spot(l, right, s.s + 1.05, -0.5 * l.side, -0.5) + l.along * beside(l, s.s) -- through between the ropes, the rung in the bend of the arm
	if free == "R" then handR, handL = handR:Lerp(brow, look), handL:Lerp(hook, look) else handL, handR = handL:Lerp(brow, look), handR:Lerp(hook, look) end
	return {
		root = root, pose = pose, handR = handR, handL = handL,
		-- (the front of the boot is on the rung: the ankle stands behind it and a little higher)
		footR = grip(false, 1, 0, -2.95) + l.up * 0.34 + l.out * 0.44, footL = grip(false, -1, 1, -2.6) + l.up * 0.34 + l.out * 0.44,
		onHandR = 1, onHandL = 1,
		onFootR = 1, onFootL = 1, done = false, mode = s.mode,
	}
end

-- Round the last rope from the deck to the outside, one foot on the rail; u from 0 (on the deck) to 1 (on the rungs).
local function round(s: State, u: number, ask: Ask, deckY: number): Shape
	local l = s.ladder
	local to = climbing(s, ask)
	local e = l.entry
	local rope = l.foot + l.along * l.gate -- the last rope (or the first), made fast to the rail
	local rail = rope.Y
	local p, q = s.from, to.root.Position
	-- three places the body goes through: beside the rope on the deck, on the rail past the rope, on the rungs
	local over = Vector3.new(rope.X + l.side * 0.55, rail + 2.75 + l.lift, rope.Z + 1.15 * e)
	local k = smooth(u)
	local a, b = p:Lerp(over, k), over:Lerp(q, k)
	local at = a:Lerp(b, k) + Vector3.new(0, 0.55 * math.sin(math.pi * k) * (1 - k), 0)
	if s.mode == "on" then at += s.way * (s.t * math.exp(-9 * s.t) * (1 - k)) end
	-- it turns about the rope: from where it looked, past the open sea, to face the ropes
	local endYaw = math.atan2(-to.root.LookVector.X, -to.root.LookVector.Z)
	local sg = l.side * e
	local turn = (endYaw - s.yaw) * sg % (2 * math.pi) * sg -- always towards the rope it holds
	if math.abs(turn) > 1.85 * math.pi then turn -= 2 * math.pi * sg end
	local flat = CFrame.new(at) * CFrame.Angles(0, s.yaw + turn * smooth((u - 0.12) / 0.8), 0) * CFrame.Angles(-0.3 * math.sin(math.pi * u), 0, sg * 0.34 * math.sin(math.pi * u))
	local late = smooth((u - 0.72) / 0.28)
	local pose: { [string]: { number } } = {}
	local swing = math.sin(math.pi * u)
	local near, far = if sg > 0 then "L" else "R", if sg > 0 then "R" else "L"
	pose.R, pose.W, pose.N = { 0, 0, 0 }, { -10 * swing, 18 * sg * swing, 0 }, { 6, 24 * sg * swing, 0 }
	pose[near .. "S"], pose[near .. "E"], pose[near .. "W"] = { 95, 0, -20 * sg }, { 18, 0, 0 }, { 0, 0, 0 }
	pose[far .. "S"], pose[far .. "E"], pose[far .. "W"] = { 20 + 70 * u, 0, 34 * sg * swing }, { 30, 0, 0 }, { 0, 0, 0 }
	pose[near .. "H"], pose[near .. "K"], pose[near .. "A"] = { 60 * swing, 0, 0 }, { -50 * swing - 8, 0, 0 }, { 0, 0, 0 }
	pose[far .. "H"], pose[far .. "K"], pose[far .. "A"] = { -26 * math.sin(math.pi * math.min(1, u * 1.3)) + 45 * late, 0, 12 * sg * swing }, { -30 - 30 * late, 0, 0 }, { -18, 0, 0 }
	for _, key in POSE do
		local x, y = pose[key], to.pose[key]
		pose[key] = { mix(x[1], y[1], late), mix(x[2], y[2], late), mix(x[3], y[3], late) }
	end
	local hold = rope + (l.top - rope).Unit * 3.6 -- the hand it swings from
	local step = Vector3.new(rope.X, rail + 0.42, rope.Z + 0.75 * e)
	local grab, stand = smooth((u - 0.06) / 0.16), smooth((u - 0.16) / 0.16)
	local nearHand, farHand = (to :: any)["hand" .. near], (to :: any)["hand" .. far]
	local leave = smooth((u - 0.64) / 0.34) -- this foot goes from the rail to its rung round the outside
	local shape: any = {
		root = flat:Lerp(to.root, late), pose = pose, done = false, mode = s.mode,
		["hand" .. near] = hold:Lerp(nearHand, smooth((u - 0.74) / 0.26)), ["onHand" .. near] = grab,
		["hand" .. far] = farHand, ["onHand" .. far] = smooth((u - 0.6) / 0.24),
		["foot" .. near] = step:Lerp((to :: any)["foot" .. near], leave) + l.out * (0.9 * math.sin(math.pi * leave)), ["onFoot" .. near] = stand,
		["foot" .. far] = (to :: any)["foot" .. far], ["onFoot" .. far] = smooth((u - 0.7) / 0.26),
	}
	return shape
end

-- The steps inside a high bulwark, before the ropes and after them.
local function wall(s: State, dt: number, ask: Ask): Shape
	local l = s.ladder
	local go = math.clamp(ask.climb, -1, 1)
	if s.down then go = -1 end
	s.v += (go * (if go > 0 then C.Up else C.Down) - s.v) * (1 - math.exp(-C.Gain * 1.6 * dt))
	s.s = math.clamp(s.s + s.v * dt, l.first, l.last)
	local shape = climbing(s, ask)
	if s.enter then
		local k = smooth(s.t / C.WallIn)
		shape.root = s.enter:Lerp(shape.root, k)
		shape.onHandR, shape.onHandL, shape.onFootR, shape.onFootL = k, k, k, k
		if k >= 1 then s.enter = nil end
	end
	if s.s >= l.last and not s.down and s.t > C.WallIn then
		if ask.over then
			s.mode, shape.mode, shape.done = "top", "top", true
			return shape
		end
		local at = shape.root
		s.mode, s.t, s.ladder, s.s, s.v = "on", 0, s.main, s.main.first, 0
		s.from, s.yaw, s.way = at.Position, math.atan2(-at.LookVector.X, -at.LookVector.Z), Vector3.new(0, math.max(at.LookVector.Y, 0), 0)
	elseif s.s <= l.first and go <= 0 and s.t > C.WallIn then
		shape.done = true
	end
	return shape
end

function RigClimb.step(s: State, dt: number, ask: Ask): Shape
	local l = s.ladder
	s.t += dt
	local deckY = s.from.Y - 3
	if s.mode == "wall" then return wall(s, dt, ask) end
	-- the ship leans: ropes that hang out over the water let the body swing away from them, and back against them
	local want = math.clamp((ask.roll or 0) * 0.9, -0.22, 0.42)
	s.swayV += ((want - s.sway) * 46 - s.swayV * 7) * dt
	s.sway += s.swayV * dt
	if s.mode == "on" then
		local u = s.t / (C.SwingSeconds)
		if u < 1 then return round(s, u, ask, deckY) end
		s.mode, s.t = "climb", 0
	elseif s.mode == "off" then
		local u = 1 - s.t / (C.OffSeconds)
		local shape = round(s, math.max(u, 0), ask, deckY)
		shape.done = u <= 0
		if shape.done and s.main.wall then -- down the steps inside the bulwark
			shape.done = false
			s.mode, s.t, s.ladder, s.enter = "wall", 0, s.main.wall, shape.root
			s.s, s.v, s.down = s.ladder.last, -2, true
		end
		return shape
	end
	local rest = math.abs(s.v) < 0.4 and s.slide < 0.05
	if ask.slide and s.mode == "climb" and s.s > l.first + 6 then s.mode = "slide" end
	if s.mode == "slide" then
		local left = s.s - l.first
		local most = math.sqrt(2 * C.SlideBrake * math.max(left, 0)) -- what can still be caught before the rail
		local fall = math.min(-s.v + C.SlidePull * smooth(s.slide * 1.6) * dt, C.Slide, most)
		s.brake += ((if fall >= most - 0.01 then 1 else 0) - s.brake) * (1 - math.exp(-16 * dt))
		s.v = -fall
		s.s = math.max(l.first, s.s + s.v * dt)
		if left < 0.05 then s.mode, s.v = "climb", 0 end
	else
		s.brake += -s.brake * (1 - math.exp(-7 * dt))
		local go = math.clamp(ask.climb, -1, 1)
		local speed = if go > 0 then (if ask.fast then C.UpFast else C.Up) else C.Down
		if math.abs(go) > 0.05 and s.look < 0.4 then
			s.v += (go * speed - s.v) * (1 - math.exp(-C.Gain * dt))
		else -- finish the step: come to rest where every hand and foot is on its rung
			local ahead = s.s + s.v * 0.16
			local goal = math.clamp(math.round(ahead / l.rung) * l.rung, l.first, l.last)
			local w = 9
			s.v += ((goal - s.s) * w * w - 2 * w * s.v) * dt
		end
		s.s += s.v * dt
		if s.s >= l.last then s.s, s.v = l.last, math.min(s.v, 0) end
		if s.s <= l.first then s.s, s.v = l.first, math.max(s.v, 0) end
		if ask.off and rest and s.s <= l.first + 0.1 then s.mode, s.t = "off", 0 end
	end
	local gliding = if s.mode == "slide" then 1 else 0
	s.slide += (gliding - s.slide) * (1 - math.exp(-(if gliding == 1 then 11 else 9) * dt))
	s.aft += ((if l.middle then 0 else gliding) - s.aft) * (1 - math.exp(-8 * dt))
	s.look += ((if ask.look and rest and s.mode == "climb" then 1 else 0) - s.look) * (1 - math.exp(-6 * dt))
	return climbing(s, ask)
end

-- Somebody else on the ropes, known only by where they are: the same shape for the same place. at: studs along the ropes to the middle of the body.
function RigClimb.show(l: Ladder, at: number, v: number, slide: number, look: number): Shape
	local s = RigClimb.new(l, Vector3.zero, 0)
	s.ladder, s.mode, s.s, s.v, s.slide, s.aft, s.look = l, "climb", math.clamp(at - C.Lift, l.first, l.last), v, slide, if l.middle then 0 else slide, look
	return climbing(s, { climb = 0 })
end

-- Measured on the models (tools/animlab/holds.py, clear_climb.py), starboard side: the foot of the first and the last rope of a set, where they meet; how high the way is free;
-- the inside of the bulwark where the climb begins. Coaster and bell tender are too small, lifter and ironside have no shrouds.
type Set = More & { at: { number } }
local SETS: { [string]: { Set } } = {
	StormCutter = { { at = { 7.65, 5.73, -5.94, 7.95, 5.67, -1.35, 0.81, 58.05, -4.03 } } },
	Longship = { { at = { 9.68, 5.94, 2.70, 9.55, 5.95, 8.10, 0.81, 58.05, 1.62 }, wall = { 9.75, 2.16, 8.85, 5.95 }, beside = 2.4 } },
	Cog = { { at = { 14.94, 12.42, -1.35, 14.63, 12.81, 10.53, 0.81, 74.25, -0.42 }, wall = { 14.75, 8.64, 13.65, 12.81 }, middle = true, beside = 3.6 } },
	WhiteOak = { { at = { 17.41, 17.97, -15.60, 17.78, 17.70, -9.88, 0.78, 78.00, -15.98 }, cap = 54, wall = { 17.1, 11.8, 15.6, 18.0 }, entry = -1, lift = 1.4, beside = 2.4 } }, -- (spare timber lies inside the other ropes)
	Jaeger = { -- between two of her ribs
		{ at = { 18.83, 20.43, 13.26, 18.62, 20.59, 18.98, 0.78, 85.80, 11.31 }, cap = 54, wall = { 18.3, 13.6, 16.6, 20.5 }, lift = 2.2, above = 1, through = true, middle = true, beside = 2.4 },
		{ at = { 15.80, 22.66, -39.00, 16.73, 21.93, -33.28, 0.78, 78.00, -38.10 }, cap = 44, wall = { 15.9, 13.6, 13.9, 22.6 }, lift = 0.5, through = true, middle = true },
	},
	-- her ropes stand on the walk behind the battlements, clear of them
	Bulwark = { { at = { 31.0, 44.1, 7.75, 31.0, 44.1, 31.0, 0.93, 107.88, 3.41 }, cap = 58, middle = true, strung = true }, { at = { 31.0, 44.1, -66.65, 31.0, 44.1, -43.4, 0.93, 138.63, -70.99 }, cap = 90, middle = true, strung = true, beside = 4.5 } },
	Deepmaw = { { at = { 21.33, 31.19, -57.20, 22.95, 30.0, -43.68, 0.78, 101.40, -57.90 }, strung = true, cap = 62, wall = { 22.7, 19.9, 20.5, 29.9 } } },
}
local made: { [string]: { Ladder } } = {}

-- Every set of shrouds of a hull that leads to a mast worth climbing, both sides; empty for the small ones.
function RigClimb.ladders(hull: string): { Ladder }
	local list = made[hull]
	if not list then
		list = {}
		for _, set in SETS[hull] or {} do
			local r = set.at
			for _, x in { 1, -1 } do
				table.insert(list, RigClimb.ladder(Vector3.new(x * r[1], r[2], r[3]), Vector3.new(x * r[4], r[5], r[6]), Vector3.new(x * r[7], r[8], r[9]), set))
			end
		end
		made[hull] = list
	end
	return list
end

-- Is this place of a ship (ship space) near enough to ropes that are climbed?
function RigClimb.near(hull: string, at: Vector3): boolean
	for _, l in RigClimb.ladders(hull) do
		local d = at - l.foot
		if (d - l.up * math.clamp(d:Dot(l.up), 0, l.long)).Magnitude < C.Slack then return true end
	end
	return false
end

-- Both ends of every rung feet and hands use, for whoever draws them.
function RigClimb.rungs(l: Ladder): { { Vector3 } }
	local list = {}
	local top = if l.taper == 0 then l.long - 0.2 else l.last + 3 * l.rung
	for i = 1, math.floor(top / l.rung) do
		local at, w = l.foot + l.up * (i * l.rung), math.max(room(l, i * l.rung), 0.15)
		table.insert(list, { at - l.along * w, at + l.along * w })
	end
	return list
end

return RigClimb
