--!strict
-- Purpose: how the FieldKeeper moves without a sleeper: low over the ground like a bug, and up like a snake only to strike. Maths only.
-- Dependencies: MotionMath, KeeperMotion (attacks, plates, eye).
-- Public: KeeperCrawl.new(parts, seed?) -> state; update(state, dt, input) -> pose, extra; Lower, RiseSeconds.
--
-- parts and pose are KeeperMotion's: studs from the root, which here is an empty point 3 studs above the ground under its middle, forward -Z.
-- Its feet stay where they are on the ground; the spine follows the way the head went, one piece after the other.
-- On a sleeper KeeperMotion moves it alone; nothing here changes that.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local KM = require(script.Parent:WaitForChild("KeeperMotion")) :: any

type Part = { parent: string?, pivot: Vector3, centre: Vector3 }
export type Input = {
	root: CFrame, -- upright, in the world
	look: Vector3?, -- the head of whoever is nearest, in the world
	up: boolean?, -- it stands up to fight: from RiseSeconds before the first attack until after the last
	move: string?, frame: number?, -- an attack of KeeperMotion.Moves and its frame, 60 a second; the next may cut in once it has struck
	hurt: boolean?,
}

local KeeperCrawl = {}

local CFG = {
	Hip = 3, -- studs from the ground to the root
	Low = 1.36, Walk = 0.2, -- studs from the ground to the middle of the trunk at rest, and higher on its way
	Middle = 1.6, -- studs the trunk's joint lies behind the root
	-- how each part of the spine lies, degrees about the side axis against the horizon (90 = as on a sleeper, upright)
	Lie = { Trunk = -96, Neck = -40, Crown = 56.5, Head = 74, Tail = -84, TailEnd = -66 },
	Notice = 26, Stare = 9, -- studs: closer than the first it stops feeding its way and turns its head; degrees the head comes up then
	Shut = 3.4, -- how far past their place the folds close in peace, in shares of how far a fight opens them
	Blink = 5.5, Breath = 4.2, Heave = 0.05,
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
	Rise = 0.55, Sink = 0.6, -- seconds each part takes to go up, and to pour down again
	RiseLater = { Tail = 0.08, TailEnd = 0.1, Trunk = 0.12, Neck = 0.24, Crown = 0.34, Head = 0.42 }, -- seconds: it rolls up from the tail...
	SinkLater = { Head = 0, Crown = 0.06, Neck = 0.13, Trunk = 0.18, Tail = 0.26, TailEnd = 0.32 }, -- ...and pours down head first
	-- a strike runs through it from the tail to the head. Degrees each part draws back into an S, and then throws forward; to the side: it winds up away from the blow and unwinds with it
	Draw = { TailEnd = 4, Tail = -2, Trunk = 9, Neck = 15, Crown = -16, Head = -7 }, Throw = { TailEnd = -8, Tail = 12, Trunk = -15, Neck = -17, Crown = 6, Head = 17 },
	Wind = { TailEnd = 16, Tail = 10, Trunk = 13, Neck = 8, Crown = 7, Head = -20 },
	Late = { TailEnd = 0, Tail = 0.5, Trunk = 1.5, Neck = 3, Crown = 4.5, Head = 5.5 }, -- frames
	Back = 1.3, Lunge = 2.8, -- studs all of it goes back before a strike and forward with it
	Side = { Lash = -1, Sweep = 1.5, Embrace = 0 }, -- which way it winds up, and how much
	Weave = { Trunk = 5, Neck = -7, Crown = -5, Head = 6, Tail = 5, TailEnd = 8 }, WeaveTime = 2.6, -- degrees it sways between two strikes; seconds
	Spread = 1.1, -- studs the front legs stand away from where they hold a sleeper
	Floor = 0.16, -- studs the long arms stay above the ground
}
KeeperCrawl.Lower = CFG.Lower
KeeperCrawl.RiseSeconds = CFG.RiseLater.Head + CFG.Rise

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local SPINE = { "Trunk", "Neck", "Crown", "Head", "Tail", "TailEnd" }

type Leg = {
	near: string, far: string?, parent: string, side: number, rank: number, hip: Vector3, knee: Vector3?, tip: Vector3,
	spot: Vector3, foot: Vector3?, from: Vector3, since: number, long: number, up: boolean, stays: boolean, back: number?,
}
type Arm = { names: { string }, rest: { Vector3 }, long: { number }, side: number, foot: Vector3?, from: Vector3, since: number, step: number, up: boolean }
export type State = {
	parts: { [string]: Part }, motion: any, pose: { [string]: CFrame }, springs: { [string]: any }, yaw: { [string]: any }, legs: { Leg }, arms: { Arm }, folds: { string }, skin: { { name: string, out: Vector3, row: number } },
	t: number, seed: number, stride: number, last: CFrame?, speed: number, way: Vector3, tidyAt: number, headAt: CFrame, heading: number,
	tall: boolean, tallAt: number, ups: { [string]: number },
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
		parts = parts, motion = KM.new(parts), pose = {}, springs = {}, yaw = {}, legs = {}, arms = {}, folds = {}, skin = {},
		t = 0, seed = seed or 1, stride = 0, last = nil, speed = 0, way = Vector3.new(0, 0, -1), tidyAt = 0, headAt = CFrame.new(), heading = 0,
		tall = false, tallAt = -10, ups = {},
	}
	for name, part in parts do
		local row = string.match(name, "^Swell(%d)")
		local right, left = row and parts["Swell" .. row .. "Right"], row and parts["Swell" .. row .. "Left"]
		if row and right and left and not string.match(name, "Under$") then
			-- up and out, away from the belly
			local out = part.pivot - (right.pivot + left.pivot) / 2
			table.insert(state.skin, { name = name, out = (out.Unit * 0.6 + Vector3.new(0, 0, 1)).Unit, row = tonumber(row) :: number })
		end
		if string.match(name, "^Fold") then table.insert(state.folds, name) end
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
		if #names > 0 then table.insert(state.arms, { names = names, rest = rest, long = long, side = if parts[names[1]].pivot.X > 0 then 1 else -1, foot = nil, from = Vector3.new(), since = 0, step = 0.2, up = false }) end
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

local function walk(state: State, dt: number, input: Input, world: { [string]: CFrame }, raise: number)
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
			to = to:Lerp(from + held * (leg.tip + Vector3.new(CFG.Spread * leg.side, 0, 0) - leg.hip), off)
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

function KeeperCrawl.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t, parts, pose = state.t, state.parts, state.pose
	local frame = input.frame or 0
	local root = input.root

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

	-- plates, eye, folds and the striking arms come from the motion on a sleeper
	local head = parts.Head
	local look: Vector3? = nil
	if input.look and head then look = head.pivot + state.headAt:PointToObjectSpace(root:PointToObjectSpace(input.look)) end
	local awake = input.move ~= nil or input.hurt or (look ~= nil and (input.look :: Vector3 - root.Position).Magnitude < CFG.Notice)
	local from, extra = KM.update(state.motion, dt, { mode = "fighting", look = look, move = input.move, frame = frame, hurt = input.hurt })
	for name, cf in from do pose[name] = cf end
	-- in peace the folds close to a point (no head is between them) and it blinks now and then ("still" would swallow, and there is nobody to swallow from)
	local alert = soft(state, "alert", if awake then 1 else 0, 7, dt)
	for _, name in state.folds do pose[name] = CFrame.new():Lerp(from[name], alert - CFG.Shut * (1 - alert)) end
	if pose.LidUpper and pose.LidLower then
		local shut = MM.pulse((t + 1.3 * state.seed) % CFG.Blink, 0.2, 0.3) * (1 - alert)
		pose.LidUpper *= CFrame.Angles(rad(-47 * shut), 0, 0)
		pose.LidLower *= CFrame.Angles(rad(28 * shut), 0, 0)
	end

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
	local move = input.move and KM.Moves[input.move]
	-- how far it is drawn back, and thrown forward, at this moment of a strike; softly, so the next one takes over where this one is
	local function strike(late: number): (number, number)
		if not move then return 0, 0 end
		local f = frame - late
		return MM.swell(f, 2, move.still[1] - 3, move.still[2] - 3, move.hit[1] + 3), MM.swell(f, move.still[2] - 3, move.hit[1] + 4, move.hit[2] - 2, move.hit[2] + 30)
	end
	local drawn, thrown = strike(CFG.Late.Trunk)
	drawn, thrown = soft(state, "drawn", drawn, 40, dt), soft(state, "thrown", thrown, 40, dt)
	upAt += Vector3.new(0, -0.25 * drawn - 0.3 * thrown, CFG.Back * drawn - CFG.Lunge * thrown)
	local aims = if move then (CFG.Side :: any)[input.move] else 0
	local sways = soft(state, "sways", if move and frame < move.hit[2] + 8 then 0 else 1, 5, dt)
	local at = lieAt:Lerp(upAt, raise) + Vector3.new(0, 0.35 * sin(pi * raise), 0.5 * sin(pi * raise)) -- it draws back as it goes up
	local world: { [string]: CFrame } = {}
	for _, name in SPINE do
		local part = parts[name]
		local up = if name == "Trunk" then nil else part.parent
		local low = if up then lie[up]:Inverse() * lie[name] else lie[name]
		local tall = (if name == "Head" then CFrame.Angles(0, rad(extra.N[2] + 0), 0) else from[name].Rotation) * CFrame.Angles(rad(rears[name] or 0), 0, 0)
		local back, forth = strike((CFG.Late :: any)[name])
		local lean = soft(state, "lean" .. name, (CFG.Draw :: any)[name] * back + (CFG.Throw :: any)[name] * forth, 40, dt)
		local wind = soft(state, "wind" .. name, (CFG.Wind :: any)[name] * aims * (back - 1.1 * forth), 40, dt)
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

	walk(state, dt, input, world, raise)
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
	return pose, extra
end

return KeeperCrawl
