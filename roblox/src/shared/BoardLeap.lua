--!strict
-- Purpose: boarding a ship lashed alongside: a foot on the own rail, the leap, and either landing on her deck in a run or catching her rail and hauling over it. Pure maths, no instances.
-- Dependencies: WaterEdge (the haul over the rail is the same one as out of the water). Whoever moves the body places the root by `Shape` and plants hands and feet with WeaponAnims.armTo / legTo.
-- Public: BoardLeap.reach(gap, rise, high) -> "land" | "top" | "catch" | nil; .new(from, gap, rise, stand, high?) -> State; .step(s, dt, live, run) -> Shape; .CFG

local WaterEdge = require(script.Parent:WaitForChild("WaterEdge"))

local BoardLeap = {}

BoardLeap.CFG = {
	Clear = 13, Far = 26, -- studs between the two sides: up to the first the feet reach her deck, up to the second (ShipConfig.Combat.BoardRange) the hands reach her rail
	Rise = 1.6, RiseFar = 6, -- how much higher her rail may stand than the own one for either
	Low = 14, LowFar = 8, -- and how much lower: a leap down, and hands on a rail far below
	High = 4.5, HighMost = 14, -- studs from her deck to the top of her rail: over the first the feet land on the rail and step down from there, over the second nobody jumps
	Spring = 6, -- studs/s upwards a leap has at least, also one that goes down
	StepSeconds = 0.36, Coil = 0.6, Crouch = 0.85, Past = 1.35, Dip = 0.3, -- onto the own rail, the part of it until the push begins, how deep the knees go before it; how far past the rail, and how low, the body is when the foot leaves it
	Speed = 25, Least = 0.5, Most = 1.02, -- studs/s over the water, and the shortest and longest time in the air
	Fall = 46, -- studs/s2: how heavy the body is in the air
	Over = 3.4, -- studs behind her rail where the feet come down
	Hang = 0.44, Stretch = 0.15, Brake = 2.3, Side = 1.6, Palm = 0.25, HangUp = -1.6, HangBack = 1.5, -- caught: seconds until the haul begins, and where the body hangs from the rail; Stretch: how much further the arms give under the weight; Brake: studs under the body's middle where the feet meet her planks, Side: how far out from the rail those are, Palm: how far out the hands lie on it
	Drop = 64, -- studs/s2: down from her rail
	Run = 17, -- studs/s it goes on with
}
local C = BoardLeap.CFG

-- What moves while the body is in the air. All in the space the body moves in (the world, or either ship's own).
-- rail: the point of the own rail it leaves from; lip: the point of her rail straight ahead; into: level, from the own ship to her; deck: the height of her deck behind the lip
export type Live = { rail: Vector3, lip: Vector3, into: Vector3, deck: number }
export type State = { mode: string, t: number, kind: string, from: Vector3, long: number, gap: number, stand: number, start: Vector3?, last: Vector3?, speed: Vector3, climb: any, lead: number }
export type Shape = {
	root: CFrame, pose: { [string]: { number } }, speed: number, done: boolean, mode: string,
	handR: Vector3, handL: Vector3, hands: number, footR: Vector3, footL: Vector3, onFootR: number, onFootL: number,
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function BoardLeap.reach(gap: number, rise: number, high: number): string?
	if high > C.HighMost then return nil end
	if gap <= C.Clear and rise <= C.Rise and rise >= -C.Low then return if high > C.High then "top" else "land" end
	if gap <= C.Far and rise <= C.RiseFar and rise >= -C.LowFar then return "catch" end
	return nil
end

-- high: her rail over her deck
function BoardLeap.new(from: Vector3, gap: number, rise: number, stand: number, high: number?): State
	local kind = BoardLeap.reach(gap, rise, high or 0) or "catch"
	local down = math.max(0, -(if kind == "land" then rise - (high or 0) else rise))
	local fall = (C.Spring + math.sqrt(C.Spring * C.Spring + 2 * C.Fall * down)) / C.Fall -- a leap down takes as long as the fall
	local long = math.clamp(math.max((gap + 1) / C.Speed, if down > 1 then fall else 0), C.Least, C.Most)
	return { mode = "step", t = 0, kind = kind, from = from, long = long, gap = gap, stand = stand, start = nil, last = nil, speed = Vector3.zero, climb = nil, lead = 0 }
end

local NAMES = { "W", "N", "RS", "RSz", "RE", "LS", "LSz", "LE", "RH", "RK", "RA", "LH", "LK", "LA", "lean" }
local KEY: { [string]: { number } } = {
	--        W,   N,  RS, RSz, RE,  LS, LSz, LE,  RH,  RK,  RA,  LH,  LK,  LA, lean
	run = { -8, 6, -42, 6, 70, 48, -6, 80, 52, -78, 0, -22, -34, -20, 14 },
	coil = { -26, 30, -58, 14, 34, -62, -14, 30, 70, -92, 10, 74, -108, 30, 20 }, -- deep knees on the rail, both arms back
	push = { -14, 24, 100, 20, 34, 84, -20, 40, 96, -98, 8, -40, -6, -46, 32 }, -- one foot pushes off the rail, its leg long behind, the other knee high, chest and both arms on their way over
	fly = { -10, 24, 108, 24, 12, 96, -28, 16, 92, -46, 8, -46, -26, -44, 24 }, -- one long stride over the water, both arms reaching for her
	land = { -16, 2, 10, 44, 44, 38, -36, 52, 46, -20, 10, 6, -70, -20, 3 }, -- the right foot reaches for the deck
	reach = { 2, 24, 150, 12, 12, 146, -12, 14, 92, -96, 4, 70, -102, -4, 8 }, -- both hands go for the rail, the knees are drawn up before the catch
	hang = { 10, 30, 172, 8, 8, 172, -8, 8, 62, -76, -16, 42, -62, -22, 2 }, -- the legs come through against her side
	swing = { 16, 34, 176, 6, 2, 176, -6, 2, 70, -40, 6, 52, -24, 2, -6 }, -- arms long, the feet go ahead to brake on her planks
	over = { -4, 4, -45, 12, 75, 55, -12, 80, -6, -22, 0, 62, -88, -10, 25 }, -- the end of WaterEdge.climb
	low = { 6, 28, 168, 8, 12, 168, -8, 12, 14, -36, -28, 2, -36, -28, 4 },
}
local function mix(a: { number }, b: { number }, w: number): { number }
	local o = table.create(#a)
	for i = 1, #a do o[i] = a[i] + (b[i] - a[i]) * w end
	return o
end
local function shape(v: { number }): ({ [string]: { number } }, number)
	local n: { [string]: number } = {}
	for i, name in NAMES do n[name] = v[i] end
	return {
		R = { 0, 0, 0 }, W = { n.W, 0, 0 }, N = { n.N, 0, 0 }, RS = { n.RS, 0, n.RSz }, RE = { n.RE, 0, 0 }, RW = { 0, 0, 0 }, LS = { n.LS, 0, n.LSz }, LE = { n.LE, 0, 0 }, LW = { 0, 0, 0 },
		RH = { n.RH, 0, 4 }, RK = { n.RK, 0, 0 }, RA = { n.RA, 0, 0 }, LH = { n.LH, 0, -4 }, LK = { n.LK, 0, 0 }, LA = { n.LA, 0, 0 },
	}, math.rad(n.lean)
end

function BoardLeap.step(s: State, dt: number, live: Live, run: number): Shape
	s.t += dt
	local into = live.into
	local yaw = math.atan2(-into.X, -into.Z)
	local across = Vector3.new(-into.Z, 0, into.X)
	local palm = function(sg: number): Vector3 return live.lip + across * (0.72 * sg) - into * C.Palm + Vector3.new(0, 0.12, 0) end
	local out: Shape = { root = CFrame.identity, pose = {}, speed = 0, done = false, mode = s.mode, handR = palm(1), handL = palm(-1), hands = 0,
		footR = live.lip, footL = live.rail + Vector3.new(0, 0.42, 0) - across * 0.3, onFootR = 0, onFootL = 0 }
	local at, v = Vector3.zero, KEY.run
	local planks = function(sg: number, low: number): Vector3 return live.lip + across * (0.5 * sg) - into * C.Side + Vector3.new(0, C.HangUp - C.Brake - low, 0) end
	if s.mode == "hang" then out.footR, out.footL = planks(1, 0), planks(-1, 0.55) end
	if s.mode == "step" then -- the last stride goes up onto the rail
		local u = s.t / C.StepSeconds
		local top = live.rail + Vector3.new(0, s.stand - 0.25 - C.Dip * smooth((s.t / C.StepSeconds - C.Coil) / (1 - C.Coil)), 0) + into * C.Past
		local k = math.min(u, 1)
		local deep = smooth(k / C.Coil) * (1 - smooth((k - C.Coil) / (1 - C.Coil))) -- down into the knees, then all of it into the leap
		at = s.from:Lerp(top, k) + Vector3.new(0, (top.Y - s.from.Y) * (smooth(k / 0.75) - k) * 0.7 - C.Crouch * deep, 0)
		v = mix(mix(KEY.run, KEY.coil, smooth(k / C.Coil)), KEY.push, smooth((k - C.Coil) / (1 - C.Coil)))
		out.onFootL = smooth(u / 0.45)
		if u >= 1 then s.mode, s.t, s.start = "air", 0, at end
	elseif s.mode == "air" then
		local from = s.start :: Vector3
		local T = s.long
		local u = math.min(1, s.t / T)
		local goal = if s.kind == "land" then Vector3.new(live.lip.X, live.deck + s.stand, live.lip.Z) + into * C.Over
			elseif s.kind == "top" then live.lip + Vector3.new(0, s.stand - 0.25, 0) + into * 0.15
			else live.lip + Vector3.new(0, C.HangUp, 0) - into * C.HangBack
		at = from:Lerp(goal, u) + Vector3.new(0, 0.5 * C.Fall * T * T * u * (1 - u), 0)
		if s.kind ~= "catch" then
			v = mix(mix(KEY.push, KEY.fly, smooth(u / 0.4)), KEY.land, smooth((u - 0.5) / 0.42))
		else
			v = mix(mix(KEY.push, KEY.fly, smooth(u / 0.34)), KEY.reach, smooth((u - 0.36) / 0.4))
			out.hands = smooth((u - 0.6) / 0.4)
		end
		out.onFootL = 1 - smooth(s.t / 0.07)
		if u >= 1 then
			s.t = 0
			s.speed = if s.last then (at - s.last) / math.max(dt, 1 / 1000) else Vector3.zero
			if s.kind == "land" then
				out.done, out.speed = true, C.Run * run
			elseif s.kind == "top" then -- one foot on her bulwark, and on
				s.mode, s.lead, s.start, s.last = "drop", C.Run * math.max(run, 0.45) * 0.75, at, nil
			else
				s.mode = "hang"
			end
		end
	elseif s.mode == "hang" then -- the weight comes into the arms: down and in towards her side, and back
		local u = s.t / C.Hang
		local give = s.t * math.exp(-15 * s.t)
		local inward = math.min(s.speed:Dot(into), 22)
		at = live.lip + Vector3.new(0, C.HangUp, 0) - into * C.HangBack + into * (inward * give * 0.8) + Vector3.new(0, math.max(s.speed.Y, -22) * give * 0.2 - C.Stretch * math.sin(math.pi * math.min(u, 1)), 0)
		v = mix(mix(KEY.reach, KEY.swing, smooth(u / 0.35)), KEY.low, smooth((u - 0.5) / 0.5))
		out.hands = 1
		-- the boots meet her side, one a little before and above the other, and take the swing
		out.onFootR, out.onFootL = smooth((u - 0.08) / 0.3), smooth((u - 0.2) / 0.3)
		if u >= 1 then
			s.mode, s.t = "haul", 0
			s.lead = math.rad(v[#v])
			s.climb = WaterEdge.climb(at, live.lip, yaw, s.stand, s.lead)
		end
	elseif s.mode == "drop" then
		local high = live.lip.Y - live.deck
		local T = math.sqrt(2 * math.max(high, 0.1) / C.Drop)
		local u = math.min(1, s.t / T)
		s.start = (s.start :: Vector3) + into * (s.lead * dt)
		local off = if s.kind == "top" then 0.25 * (1 - u) else 0 -- (the foot on the bulwark was a little bent)
		at = (s.start :: Vector3) + Vector3.new(0, live.lip.Y + s.stand - off - (s.start :: Vector3).Y - high * u * u, 0)
		v = if s.kind == "top" then mix(KEY.land, KEY.fly, 0.8 * math.sin(math.pi * u)) else mix(KEY.over, KEY.land, smooth(u))
		if s.kind == "top" then out.footR, out.onFootR = live.lip + into * 0.1 + Vector3.new(0, 0.42, 0), 1 - smooth(s.t / 0.12) end
		out.speed, out.done = s.lead, u >= 1
	else
		s.climb.lip, s.climb.yaw = live.lip, yaw
		local w = WaterEdge.step(s.climb, dt, run)
		local k = 1 - smooth(s.t / 0.16)
		local low = shape(KEY.low)
		for name, q in w.pose do
			local p = low[name]
			q[1], q[2], q[3] = q[1] + (p[1] - q[1]) * k, q[2] + (p[2] - q[2]) * k, q[3] + (p[3] - q[3]) * k
		end
		local clear = smooth((s.climb.t / WaterEdge.seconds(s.climb) - 0.35) / 0.25) * (1 - smooth((s.climb.t / WaterEdge.seconds(s.climb) - 0.86) / 0.14))
		local LH, LK = w.pose.LH, w.pose.LK -- the leg that comes after is drawn up beside the body: a rail is no floor
		LH[1], LH[3], LK[1] = LH[1] + (22 - LH[1]) * clear, LH[3] - 34 * clear, LK[1] + (-118 - LK[1]) * clear
		out.root, out.pose, out.speed = w.root, w.pose, w.speed
		-- the first foot over stands on the rail itself; from there it is a step down to her deck
		out.footR = live.lip + into * 0.1 + across * 0.35 + Vector3.new(0, 0.42, 0)
		local u = s.t / WaterEdge.seconds(s.climb)
		out.onFootR = smooth((u - 0.2) / 0.3) * smooth((s.t - 0.2) / 0.12) * (1 - smooth((u - 0.6) / 0.24))
		local push = 1 - smooth(s.t / 0.2) -- the feet push off her side
		if push > 0 then
			out.footR, out.footL = planks(1, 0), planks(-1, 0.55)
			out.onFootR, out.onFootL = push, push -- (let go first, then over the rail: pulled along on the way it would turn its knee through the body)
		end
		if w.done then -- over: a step down from the rail to her planks
			s.mode, s.t, s.lead, s.start, s.last = "drop", 0, w.speed, w.root.Position, nil
		end
		out.handR, out.handL, out.hands = out.handR:Lerp(w.handR, smooth(s.t / 0.25)), out.handL:Lerp(w.handL, smooth(s.t / 0.25)), if s.mode == "haul" and s.t < 0.3 then 1 else w.hands
		return out
	end
	s.last = at
	local pose, lean = shape(v)
	out.pose = pose
	out.root = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-lean, 0, 0)
	return out
end

return BoardLeap
