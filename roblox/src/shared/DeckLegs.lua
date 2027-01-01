--!strict
-- Purpose: how a body stands, walks, braces and slides on a deck that moves. Pure maths, no instances; everything in ship space
--   (planks: x to starboard, z aft), so feet stay on their plank however the ship sails.
-- Dependencies: none. CombatClient fills `Deck` from ShipClient.deck; Locomotion poses from `State`; DeckStand.slip asks `slide` for ShipClient.carry.
-- Public: DeckLegs.new() -> State; .step(s, dt, deck) -> State; .ground(s) -> (x, z, y) -> (number, Vector3);
--   .grab(s, right, shoulder, rest, holds, speed, dt) -> (Vector3?, number); .plank(s, right, shoulder, floor, hold, w) -> (Vector3?, number); .slide(s, slopeX, slopeZ, wantX, wantZ, free, x, z, floor, dt) -> (dx, dz); .CFG

local DeckLegs = {}

DeckLegs.CFG = {
	Gravity = 70, -- studs/s2 a body is judged by: Roblox's own 196 would hardly notice a wave (looks only)
	Feel = 14, -- how closely the push of the deck is followed (per second)
	LeanRate = 7.5, LeanDamp = 0.5, LeanMost = 0.3, -- the body finds its balance: radians/s, 1 = no swing past it, radians at most
	DragRate = 13, DragDamp = 0.5, Drag = 1.1, DragMost = 0.4, -- first the hips are left behind: studs per share of gravity
	Rough = 1.4, RoughOut = 0.55, -- how quickly a rough sea is noticed, and forgotten (per second)
	Wide = 0.27, Sink = 0.1, Short = 0.18, Arms = 0.8, -- in a rough sea: each foot further out, lower hips (studs), shorter strides, arms out
	Heel = 0.1, HeelFull = 0.42, HeelWide = 0.42, HeelSink = 0.42, HeelShort = 0.42, -- from this slope on the legs stand for it, and how: feet apart, hips low, short quick steps
	Level = 0.08, -- share of the slope a standing body leans with: upright against the horizon, the knees take the rest
	HeadRate = 5, HeadShare = 0.9, -- the head comes level last (per second), and how much of the body's lean it takes back
	Reach = 0.34, ReachFull = 0.46, ReachSink = 0.3, -- from this slope on the hand on the high side goes down for the planks, and the hips with it
	Kneel = 0.75, -- studs the foot on that side is drawn back then, which leaves the knee its room
	Palm = 0.2, ArmLong = 2, PalmNear = 0.5, PalmFar = 1.3, -- that hand on the planks: how high its wrist is, how far the arm gets, how far from under the shoulder
	Uphill = 0.35, -- share of the slope the body leans against while walking up or down it
	Stagger = 0.105, StaggerAgain = 1.5, StaggerTime = 0.62, StaggerFar = 0.72, -- out of balance by this (radians) costs a catching step: seconds until the next, seconds it lasts, studs
	BraceIn = 11, BraceOut = 5, BraceWide = 0.36, BraceSink = 0.6, BraceLean = 13,
	HoldNear = 1.86, HoldRough = 0.3, HoldIn = 9, HoldOut = 7, -- a hand finds a rail or rope this near when the sea is this rough
	HoldLean = 9, HoldHip = 0.16, -- degrees and studs the body goes out to its hold
	HoldMoving = 5, -- studs/s: faster than this nobody holds on, except while bracing or sliding
	-- the rule: too steep to stand (switch: ReplicatedStorage attribute DeckSlide, see DeckStand.slip)
	SlideFrom = math.rad(22), SlideTo = math.rad(12), SlideAfter = 0.4, -- radians of felt slope, and how long it has to last
	SlidePull = 34, SlideMost = 13, SlideSteer = 0.45, SlideGrip = 30, -- studs/s2, studs/s, share of the player's own speed that still steers, how fast it stops
	SlideEdge = 0.1, -- studs from the rail at which it catches you
	TiltMost = 17, TiltSlide = 24, -- degrees the body leans at most, on its feet and sliding
	SlideSink = 0.35, SlideLean = 0.45, SlideSplit = 0.3, SlideIn = 9, SlideOut = 5,
}
local C = DeckLegs.CFG

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
-- Something to hold on to, a line from a to b in ship space: a rail, a shroud, a mast.
export type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
export type Deck = {
	x: number, z: number, yaw: number, -- the body on its planks; yaw against the ship's
	upX: number, upZ: number, -- the world's up seen from the ship: how much higher the deck gets per stud to starboard, and aft
	feltX: number, feltZ: number, -- the same as it is felt (without the bank of a whirlpool's wall)
	vx: number, vz: number, -- studs/s over the planks, by the player's own legs
	liftX: number, liftY: number, liftZ: number, -- speed of the plank underfoot in the world, turned to the ship's heading
	brace: boolean, grounded: boolean,
}
export type State = {
	x: number, z: number, upX: number, upZ: number, slidX: number, slidZ: number, -- slid: studs carried off by sliding, no steps were made for them
	lastX: number, lastY: number, lastZ: number, seen: boolean,
	pushX: number, pushY: number, pushZ: number, -- acceleration of the plank in shares of gravity, softened
	leanX: number, leanZ: number, leanVX: number, leanVZ: number, -- ship space, radians the body leans to starboard and aft
	dragX: number, dragZ: number, dragVX: number, dragVZ: number,
	rough: number, brace: number, uphill: number,
	stag: number, stagX: number, stagZ: number, stagPow: number, rest: number,
	steepFor: number, sliding: boolean, caught: number, slide: number, slideVX: number, slideVZ: number, slopeX: number, slopeZ: number,
	holdR: number, holdL: number, spotR: Vector3?, spotL: Vector3?,
	-- what Locomotion reads, in body space (right, back), studs and degrees
	tiltF: number, tiltR: number, hipX: number, hipZ: number, stepX: number, stepZ: number, wide: number, sink: number, short: number,
	arms: number, fling: number, high: number, splitX: number, splitZ: number, crouch: number,
	headF: number, headR: number, -- degrees the neck takes back
	reach: number, downR: number, downL: number, -- 0..1: too steep to stand, and how far each hand is down for the planks (the one on the high side; both with the slope straight ahead)
	kneel: number, -- studs the foot on the high side is drawn back while its hand is down
	sideR: number, -- how much higher the deck is per stud to the body's right
}

function DeckLegs.new(): State
	return {
		x = 0, z = 0, upX = 0, upZ = 0, slidX = 0, slidZ = 0, lastX = 0, lastY = 0, lastZ = 0, seen = false,
		pushX = 0, pushY = 0, pushZ = 0, leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, dragX = 0, dragZ = 0, dragVX = 0, dragVZ = 0,
		rough = 0, brace = 0, uphill = 0, stag = 0, stagX = 0, stagZ = 0, stagPow = 0, rest = 0,
		steepFor = 0, sliding = false, caught = 0, slide = 0, slideVX = 0, slideVZ = 0, slopeX = 0, slopeZ = 0, holdR = 0, holdL = 0, spotR = nil, spotL = nil,
		tiltF = 0, tiltR = 0, hipX = 0, hipZ = 0, stepX = 0, stepZ = 0, wide = 0, sink = 0, short = 1,
		arms = 0, fling = 0, high = 0, splitX = 0, splitZ = 0, crouch = 0, headF = 0, headR = 0, reach = 0, downR = 0, downL = 0, kneel = C.Kneel, sideR = 0,
	}
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function toward(at: number, to: number, rate: number, dt: number): number
	return at + (to - at) * (1 - math.exp(-rate * dt))
end
local function short(x: number, z: number, most: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m <= most then return x, z end
	return x * most / m, z * most / m
end

function DeckLegs.step(s: State, dt: number, d: Deck): State
	dt = math.clamp(dt, 1e-3, 0.1)
	s.x, s.z, s.upX, s.upZ = d.x, d.z, d.upX, d.upZ
	-- the push of the plank underfoot
	if not s.seen then
		s.seen, s.lastX, s.lastY, s.lastZ = true, d.liftX, d.liftY, d.liftZ
	end
	local function push(at: number, now: number, last: number): number
		return toward(at, math.clamp((now - last) / dt / C.Gravity, -0.6, 0.6), C.Feel, dt)
	end
	s.pushX, s.pushY, s.pushZ = push(s.pushX, d.liftX, s.lastX), push(s.pushY, d.liftY, s.lastY), push(s.pushZ, d.liftZ, s.lastZ)
	s.lastX, s.lastY, s.lastZ = d.liftX, d.liftY, d.liftZ

	-- where a balanced body would lean: into the push, and with the deck where the deck itself stands square to the pull
	local wantX, wantZ = short(s.pushX - (d.upX - d.feltX), s.pushZ - (d.upZ - d.feltZ), C.LeanMost + math.abs(d.upX - d.feltX) + math.abs(d.upZ - d.feltZ))
	local offX, offZ = wantX - s.leanX, wantZ - s.leanZ
	local steps = math.clamp(math.ceil(dt * 120), 1, 12)
	local h = dt / steps
	local lw, dw = C.LeanRate * (1 + 0.8 * s.brace), C.DragRate
	local dragToX, dragToZ = short(-s.pushX * C.Drag, -s.pushZ * C.Drag, C.DragMost)
	for _ = 1, steps do
		s.leanVX += (lw * lw * (wantX - s.leanX) - 2 * C.LeanDamp * lw * s.leanVX) * h
		s.leanVZ += (lw * lw * (wantZ - s.leanZ) - 2 * C.LeanDamp * lw * s.leanVZ) * h
		s.leanX += s.leanVX * h
		s.leanZ += s.leanVZ * h
		s.dragVX += (dw * dw * (dragToX - s.dragX) - 2 * C.DragDamp * dw * s.dragVX) * h
		s.dragVZ += (dw * dw * (dragToZ - s.dragZ) - 2 * C.DragDamp * dw * s.dragVZ) * h
		s.dragX += s.dragVX * h
		s.dragZ += s.dragVZ * h
	end
	local out = math.sqrt(offX * offX + offZ * offZ)
	local steep = math.sqrt(d.feltX * d.feltX + d.feltZ * d.feltZ)
	local wild = math.clamp(math.sqrt(s.pushX * s.pushX + s.pushZ * s.pushZ) * 3 + math.abs(s.pushY) * 1.2 + math.max(0, steep - 0.05) * 2.4, 0, 1)
	s.rough = toward(s.rough, wild, if wild > s.rough then C.Rough * 3 else C.RoughOut, dt)
	s.brace = toward(s.brace, if d.brace then 1 else 0, if d.brace then C.BraceIn else C.BraceOut, dt)
	s.slide = toward(s.slide, if s.sliding then 1 else 0, if s.sliding then C.SlideIn else C.SlideOut, dt)
	s.caught = math.max(0, s.caught - dt / 0.8)

	-- too far out of balance: a foot has to catch it. The body falls the way the deck drops from under it
	s.rest = math.max(0, s.rest - dt)
	if d.grounded and s.rest <= 0 and out > C.Stagger * (1 + 1.6 * s.brace) and not s.sliding and s.holdR + s.holdL < 0.5 then
		s.stagX, s.stagZ = -offX / out, -offZ / out
		s.stagPow = math.clamp(out / C.Stagger - 0.45, 0.5, 1.25)
		s.stag, s.rest = 1, C.StaggerAgain
	end
	s.stag = math.max(0, s.stag - dt / C.StaggerTime)
	local u = 1 - s.stag
	local step = if s.stag > 0 then smooth(u / 0.22) * (1 - smooth((u - 0.5) / 0.5)) * s.stagPow else 0

	-- into body space ---------------------------------------------------------
	local c, sn = math.cos(d.yaw), math.sin(d.yaw)
	local function own(x: number, z: number): (number, number) -- right, back
		return x * c - z * sn, x * sn + z * c
	end
	local leanR, leanB = own(s.leanX, s.leanZ)
	local upR, upB = own(d.feltX, d.feltZ)
	local dragR, dragB = own(s.dragX, s.dragZ)
	local stagR, stagB = own(s.stagX, s.stagZ)
	local pace = math.sqrt(d.vx * d.vx + d.vz * d.vz)
	local moving = smooth((pace - 1) / 5)
	-- walking up a slope the body leans into it, down a slope it holds back
	s.uphill = toward(s.uphill, moving, 6, dt)
	local slide, brace = s.slide, s.brace * (1 - s.slide)
	local lean = C.Uphill * s.uphill + C.SlideLean * slide * 2 + C.Level * (1 - moving)
	local deg = math.deg
	s.tiltR = deg(leanR + upR * lean) + stagR * step * 9
	s.tiltF = deg(leanB + upB * lean) + stagB * step * 9 - C.BraceLean * brace
	local most = C.TiltMost
	local hold = (s.holdR - s.holdL) * (1 - slide)
	s.tiltR += C.HoldLean * hold
	s.tiltR, s.tiltF = short(s.tiltR, s.tiltF, most + (C.TiltSlide - most) * slide)
	s.headR, s.headF = toward(s.headR, s.tiltR * C.HeadShare, C.HeadRate, dt), toward(s.headF, s.tiltF * C.HeadShare, C.HeadRate, dt)
	s.hipX = dragR + stagR * step * 0.34 + upR * 0.22
	s.hipZ = dragB + stagB * step * 0.34 + upB * 0.22
	s.hipX += C.HoldHip * hold
	s.stepX, s.stepZ = stagR * step * C.StaggerFar, stagB * step * C.StaggerFar
	s.sideR = select(1, own(d.upX, d.upZ))
	local calm = s.rough * (1 - 0.35 * moving)
	local heel = smooth((steep - C.Heel) / (C.HeelFull - C.Heel))
	s.reach = math.max(smooth((steep - C.Reach) / (C.ReachFull - C.Reach)) * (1 - 0.7 * moving) * (1 - brace), slide) * (1 - math.min(1, s.holdR + s.holdL))
	local across = 2.2 * s.sideR / math.max(steep, 0.05)
	s.downR, s.downL = s.reach * smooth(0.5 + across), s.reach * smooth(0.5 - across)
	s.wide = math.max(C.Wide * calm, C.HeelWide * heel, C.BraceWide * brace) * (1 - slide)
	s.sink = math.max(C.Sink * calm, C.HeelSink * heel, C.BraceSink * brace, C.ReachSink * s.reach, C.SlideSink * slide) + 0.16 * step + 0.4 * math.max(0, s.pushY) + 0.3 * smooth(s.caught * 1.6) * smooth((1 - s.caught) * 6)
	s.short = 1 - math.max(C.Short * calm, C.HeelShort * heel)
	s.crouch = brace
	s.arms = math.clamp(math.max(C.Arms * smooth(calm * 1.35), heel) + 0.5 * math.min(1, out / 0.12), 0, 1) * (1 - brace) * (1 - 0.35 * moving)
	s.fling = step * (if stagR >= 0 then 1 else -1)
	s.high = math.clamp(upR * 3.2 + upB * 1.6 + (s.tiltR - s.headR) * 0.05, -1, 1) -- never level, also with the bow up or down; the arm on the high side goes out and up, the other one hangs low
	-- sliding: one foot leads down the deck, the other trails above it
	local slope = math.max(steep, 0.05)
	s.splitX, s.splitZ = -upR / slope * C.SlideSplit * slide, -upB / slope * C.SlideSplit * slide
	return s
end

-- For Locomotion's feet: how much higher a body would stand on the plank at (x, z), and which way the plank faces.
-- `stand` is the height of a standing root over its floor.
function DeckLegs.ground(s: State, stand: number): (x: number, z: number, y: number) -> (number?, Vector3?)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local px, pz = x + s.slidX - s.x, z + s.slidZ - s.z
		return px * s.upX + pz * s.upZ + stand - y, Vector3.new(-s.upX, 1, -s.upZ).Unit
	end
end

-- One hand looks for something to hold on to, keeps the spot while the body moves, and lets go when it is out of reach. All in ship space.
-- shoulder: where that arm begins; rest: where the hand would like to be. Returns the spot and how much of the arm belongs to it, 0 to 1.
function DeckLegs.grab(s: State, right: boolean, shoulder: Vector3, rest: Vector3, holds: { Hold }, speed: number, dt: number): (Vector3?, number)
	local at, w = if right then s.spotR else s.spotL, if right then s.holdR else s.holdL
	local wants = s.brace > 0.3 or s.caught > 0.1 or speed < C.HoldMoving and s.rough > (if w > 0.5 then C.HoldRough * 0.4 else C.HoldRough)
	local far = if at then (at - shoulder).Magnitude else 0
	if at and w < 0.05 then at = nil end
	if wants and not at then
		local near = math.huge
		for _, k in holds do
			local a, b = Vector3.new(k.ax, k.ay, k.az), Vector3.new(k.bx, k.by, k.bz)
			local way = b - a
			local spot = a + way * math.clamp((rest - a):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
			local off = (spot - rest).Magnitude
			far = (spot - shoulder).Magnitude
			if far < C.HoldNear and off < near then at, near = spot, off end
		end
		if at then far = (at - shoulder).Magnitude end
	end
	local on = wants and at ~= nil and far < C.HoldNear + 0.12
	w = toward(w, if on then 1 else 0, if on then C.HoldIn else C.HoldOut, dt)
	if right then s.spotR, s.holdR = at, w else s.spotL, s.holdL = at, w end
	return at, w
end

-- Too steep to stand: the hand on the high side is down on the planks, and drags along them while the body slides. Ship space, as `grab`; floor: height of the planks.
-- hold, w: what `grab` gave this hand. Returns the two together: the spot and how much of the arm belongs to it.
function DeckLegs.plank(s: State, right: boolean, shoulder: Vector3, floor: number, hold: Vector3?, w: number): (Vector3?, number)
	local much = (if right then s.downR else s.downL) * (1 - w)
	if much < 0.01 then return hold, w end
	local slope = math.max(math.sqrt(s.upX * s.upX + s.upZ * s.upZ), 0.05)
	local down = shoulder.Y - floor - C.Palm
	local side = math.clamp(math.sqrt(math.max(C.ArmLong * C.ArmLong - down * down, 0)), C.PalmNear, C.PalmFar)
	local spot = Vector3.new(shoulder.X + s.upX / slope * side, floor + C.Palm, shoulder.Z + s.upZ / slope * side)
	return if hold then spot:Lerp(hold, w / (w + much)) else spot, w + much
end

-- The rule: too steep for too long, and whoever has no hold slides down the deck; the rail catches them. Studs in ship space for this frame.
-- slope: as felt (how much higher per stud to starboard, aft). want: the player's own speed over the planks. free: not bracing, not at a post, on the deck.
function DeckLegs.slide(s: State, slopeX: number, slopeZ: number, wantX: number, wantZ: number, free: boolean, x: number, z: number, floor: Floor, dt: number): (number, number)
	local steep = math.sqrt(slopeX * slopeX + slopeZ * slopeZ)
	local held = not free or s.brace > 0.5 or s.holdR + s.holdL > 0.8
	s.steepFor = if steep > math.sin(C.SlideFrom) and not held then s.steepFor + dt else 0
	if s.steepFor > C.SlideAfter then s.sliding = true end
	local atRail = x < floor.x0 + C.SlideEdge + 0.05 and slopeX > 0.05 or x > floor.x1 - C.SlideEdge - 0.05 and slopeX < -0.05
	if s.sliding and (steep < math.sin(C.SlideTo) or held or atRail) then
		if atRail and s.slideVX * s.slideVX + s.slideVZ * s.slideVZ > 9 then s.caught = 1 end
		s.sliding, s.steepFor = false, -C.SlideAfter
		if atRail then s.slideVX, s.slideVZ = 0, 0 end
	end
	if s.sliding then
		s.slideVX -= slopeX / steep * C.SlidePull * steep * dt
		s.slideVZ -= slopeZ / steep * C.SlidePull * steep * dt
		s.slideVX, s.slideVZ = short(s.slideVX, s.slideVZ, C.SlideMost)
	else
		local v = math.sqrt(s.slideVX * s.slideVX + s.slideVZ * s.slideVZ)
		local k = if v > 0 then math.max(0, v - C.SlideGrip * dt) / v else 0
		s.slideVX, s.slideVZ = s.slideVX * k, s.slideVZ * k
	end
	local dx, dz = s.slideVX * dt, s.slideVZ * dt
	if s.sliding then -- the legs have lost most of their say
		dx -= wantX * (1 - C.SlideSteer) * dt
		dz -= wantZ * (1 - C.SlideSteer) * dt
	end
	local nx = math.clamp(x + dx, math.min(x, floor.x0 + C.SlideEdge), math.max(x, floor.x1 - C.SlideEdge))
	local nz = math.clamp(z + dz, math.min(z, floor.z0 + C.SlideEdge), math.max(z, floor.z1 - C.SlideEdge))
	dx, dz = nx - x, nz - z
	s.slidX += dx
	s.slidZ += dz
	return dx, dz
end

return DeckLegs
