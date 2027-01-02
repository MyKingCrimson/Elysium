--!strict
-- Purpose: what keeps a kobold alive on top of its clips: its head snaps round like a lizard's and neck and chest come after, its tail trails behind every turn, it leans into a start and rocks back at a stop, its weight goes from foot to foot, it turns on the spot in small steps, its arms swing by their own weight (a heavy claw drags, and pulls it a step on when it stops), a free hand opens and grips, it pants after running.
-- Dependencies: none (maths only). Seen by this client alone.
-- Public: new(bones, seed, heavy?) -> Living (bones: its rig; heavy: { side, tip }, the arm that outweighs the other and the end of its claw); step(living, dt, sense) (sense: yaw, nod to whom it looks at, or nil; pace, studs a second; turn, radians a second; still: it stands; free: no clip has the word); draw(living, pose).
local KoboldLiving = {}

type Bones = { [string]: { parent: string?, pivot: Vector3 } }
export type Sense = { yaw: number?, nod: number?, pace: number, turn: number, still: boolean, free: boolean }
type Spring = { x: number, v: number }
type Foot = { side: string, rest: Vector3, x: number, z: number, yaw: number, to: { x: number, z: number, yaw: number }, from: { x: number, z: number, yaw: number }, u: number, aimX: number, aimZ: number }
type Arm = { side: string, way: number, heavy: number, swing: Spring, out: Spring, lag: Spring, fore: Spring }
export type Living = {
	bones: Bones, seed: number, t: number, throws: number, tail: { string }, free: number, still: number, was: number, effort: number, breath: number,
	look: { { yaw: number, nod: number, roll: number } }, to: { yaw: number, nod: number, roll: number }, lookAt: number, seen: boolean, had: number, hadNod: number,
	lean: Spring, bank: Spring, side: Spring, sideTo: number, sideAt: number, tails: { Spring }, lifts: { Spring }, flick: number, flickAt: number, flickWay: number,
	feet: { Foot }, arms: { Arm }, heavy: { side: string, tip: Vector3 }?, drag: Spring, moving: number, hang: { CFrame }?, top: number, pulled: number, stepAt: number, hipX: Spring, hipZ: Spring, hipYaw: Spring, grip: number, gripTo: number, gripAt: number,
}

local CFG = {
	Most = 0.95, Nod = 0.4, -- radians it turns its head at most
	Snap = { Off = 0.13, Every = { 0.35, 1.5 } }, -- it looks anew when whom it watches has gone so far off (radians), or after so many seconds
	Chain = { { "Head", 0.46, 0.05 }, { "Neck2", 0.24, 0.11 }, { "Neck1", 0.18, 0.18 }, { "Chest", 0.12, 0.32 } }, -- each one's share of the look, and seconds it takes: the head first
	Tilt = 0.24, -- radians it cocks its head
	About = { Yaw = 0.3, Nod = 0.12, Every = { 1.1, 4.2 } }, -- nobody there: it looks about, over what the clip does
	Lean = { Pull = 8.5, Damp = 0.42, Most = 0.22, Gain = 0.016 }, -- forward at a start, back at a stop, and it rocks
	Bank = { Pull = 9, Damp = 0.55, Gain = 0.02, Most = 0.13, Turn = 0.045 }, -- into a turn, by how fast it goes, and a little on the spot
	Side = { Studs = 0.13, Pull = 7, Damp = 0.75, Every = { 0.9, 3.4 } }, -- its weight goes over
	Steps = { Far = 0.2, Yaw = 0.3, Time = 0.15, High = 0.17, Lead = 0.1 }, -- standing: studs and radians a foot may be off before it is set down anew; seconds and studs of that step; how far ahead of the turn it goes
	Pull = { Heavy = 0.42, Light = 0.16, From = 5, Back = { 1.1, 1.9 } }, -- studs it is drawn on when it stops from such a speed; seconds until it is back
	Arms = { -- by the weight of the arm, light and heavy: how fast and how tamely it swings, how far it stays behind at a start (radians for a stud a second each second), goes out and trails in a turn, hangs back while it runs
		Pull = { 9, 4.6 }, Damp = { 0.5, 0.24 }, Start = { 0.008, 0.0095 }, Out = { 0.05, 0.13 }, Lag = { 0.05, 0.15 }, Hang = { 0.006, 0 }, Most = { 0.35, 0.85 },
		Drag = { Upper = Vector3.new(0.5, -0.5, 0.7).Unit, Claw = Vector3.new(0.2, -0.52, 0.83).Unit, Pull = 6.5, Damp = 0.42, From = 1.5, Over = 4, Hop = 0.07 }, -- on the move its heavy claw trails: which way it points then (out, up, back); how fast it gets there and swings past; from which speed on, and over how many studs a second; radians it hops over the ground
		Balance = 0.55, Body = 0.16, -- the other arm goes out against the heavy one; the chest goes with it
	},
	Grip = { Every = { 0.5, 2.6 }, Open = 0.55, Time = 0.06 }, -- its free hand
	Tail = { Gain = 0.095, Pull = { 9.5, 3.7 }, Damp = 0.38, Most = 0.34, Up = 0.05 }, -- how far a turn leaves each joint behind; root and tip
	Flick = { Long = 0.34, Most = 0.5, Every = { 2.2, 7.5 } }, -- the tip flicks
	Breath = { Long = 1.9, Short = 0.55, Deep = 0.028, Pant = 0.06 },
	Free = 9, -- how fast a clip that has the word pushes it aside
}

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

local function dice(life: Living): number
	life.throws += 1
	return hash(life.seed + life.throws * 1.618)
end

local function between(life: Living, range: { number }): number
	return range[1] + (range[2] - range[1]) * dice(life)
end

local function go(s: Spring, to: number, pull: number, damp: number, h: number)
	s.v += h * (pull * pull * (to - s.x) - 2 * damp * pull * s.v)
	s.x += h * s.v
end

local function rest(): Spring
	return { x = 0, v = 0 }
end

function KoboldLiving.new(bones: Bones, seed: number, heavy: { side: string, tip: Vector3 }?): Living
	local feet, arms = {}, {}
	for i, side in { "L", "R" } do
		local at = (bones["Toe" .. side] or bones["Foot" .. side]).pivot
		feet[i] = { side = side, rest = at, x = 0, z = 0, yaw = 0, to = { x = 0, z = 0, yaw = 0 }, from = { x = 0, z = 0, yaw = 0 }, u = 1, aimX = 0, aimZ = 0 }
		arms[i] = { side = side, way = if side == "L" then -1 else 1, heavy = if heavy and side == heavy.side then 1 else 0, swing = rest(), out = rest(), lag = rest(), fore = rest() }
	end
	local tail, tails, lifts, look = {}, {}, {}, {}
	while bones["T" .. #tail + 1] do
		table.insert(tail, "T" .. #tail + 1)
		table.insert(tails, rest())
		table.insert(lifts, rest())
	end
	for i = 1, #CFG.Chain do look[i] = { yaw = 0, nod = 0, roll = 0 } end
	return {
		bones = bones, seed = seed % 997 * 3.17, t = 0, throws = 0, tail = tail, free = 1, still = 0, was = 0, effort = 0, breath = hash(seed),
		look = look, to = { yaw = 0, nod = 0, roll = 0 }, lookAt = 0, seen = false, had = 0, hadNod = 0,
		lean = rest(), bank = rest(), side = rest(), sideTo = 0, sideAt = 0, tails = tails, lifts = lifts, flick = 9, flickAt = 2 * hash(seed + 3), flickWay = 1,
		feet = feet, arms = arms, heavy = heavy, drag = rest(), moving = 0, hang = nil, top = 0, pulled = -1, stepAt = 0, hipX = rest(), hipZ = rest(), hipYaw = rest(), grip = 0, gripTo = 0, gripAt = hash(seed + 7),
	}
end

local function look(life: Living, sense: Sense, h: number)
	local yaw, nod = sense.yaw, sense.nod or 0
	local seen = yaw ~= nil
	local S = CFG.Snap
	local off = if yaw then math.max(math.abs(yaw - life.had), math.abs(nod - life.hadNod)) else 0
	if seen ~= life.seen or life.t >= life.lookAt or off > S.Off then
		if yaw then
			life.had, life.hadNod = yaw, nod
			life.to = { yaw = math.clamp(yaw, -CFG.Most, CFG.Most), nod = math.clamp(nod, -CFG.Nod, CFG.Nod), roll = if dice(life) < 0.35 then (dice(life) * 2 - 1) * CFG.Tilt else life.to.roll * 0.6 }
			life.lookAt = life.t + between(life, S.Every)
		else
			local A = CFG.About
			life.to = { yaw = (dice(life) * 2 - 1) * A.Yaw, nod = (dice(life) * 2 - 1) * A.Nod, roll = if dice(life) < 0.3 then (dice(life) * 2 - 1) * CFG.Tilt else 0 }
			life.lookAt = life.t + between(life, A.Every)
		end
		life.seen = seen
	end
	local to = life.to
	for i, joint in CFG.Chain do
		local at, pass = life.look[i], 1 - math.exp(-h / (joint[3] :: number))
		at.yaw += (to.yaw - at.yaw) * pass
		at.nod += (to.nod - at.nod) * pass
		at.roll += (to.roll - at.roll) * pass
	end
end

-- Standing, each foot keeps its spot while the body turns over it, and steps after it when it is too far off; stopping from a run, it is drawn on a step and comes back.
local function steps(life: Living, sense: Sense, h: number)
	local S, P = CFG.Steps, CFG.Pull
	local still = sense.still and sense.free
	local feet = life.feet
	life.top = if still then life.top else math.max(math.abs(sense.pace), life.top * math.exp(-2 * h))
	if still and life.top > P.From then -- it has just stopped
		life.top, life.pulled = 0, life.t + between(life, P.Back)
		local far = if life.heavy then P.Heavy else P.Light * (0.4 + dice(life))
		for _, foot in feet do foot.aimZ = -far * (if life.heavy and foot.side == life.heavy.side or not life.heavy and foot.side == "L" then 1 else 0.7) end
		life.stepAt = life.t + 0.1
	elseif life.pulled > 0 and life.t > life.pulled then
		life.pulled = -1
		for _, foot in feet do foot.aimZ = 0 end
	end
	local spin = -sense.turn * h
	local cos, sin = math.cos(spin), math.sin(spin)
	local busy, worst, most = false, nil :: Foot?, 1
	for _, foot in feet do
		if not still then
			local keep = math.exp(-14 * h)
			foot.x *= keep foot.z *= keep foot.yaw *= keep
			foot.u, foot.aimZ = 1, 0
			continue
		end
		local function carry(at: { x: number, z: number, yaw: number }) -- what stands on the ground goes by under a body that turns
			local x, z = foot.rest.X + at.x, foot.rest.Z + at.z
			at.x, at.z = x * cos + z * sin - foot.rest.X, z * cos - x * sin - foot.rest.Z
			at.yaw += spin
		end
		if foot.u < 1 then
			busy = true
			carry(foot.from)
			foot.u = math.min(1, foot.u + h / S.Time)
			local e = foot.u * foot.u * (3 - 2 * foot.u)
			local a, b = foot.from, foot.to
			foot.x, foot.z, foot.yaw = a.x + (b.x - a.x) * e, a.z + (b.z - a.z) * e, a.yaw + (b.yaw - a.yaw) * e
		else
			carry(foot :: any)
			local off = math.max(math.sqrt((foot.x - foot.aimX) ^ 2 + (foot.z - foot.aimZ) ^ 2) / S.Far, math.abs(foot.yaw) / S.Yaw)
			if off > most then worst, most = foot, off end
		end
	end
	if worst and not busy and life.t >= life.stepAt then
		local foot = worst :: Foot
		local lead = math.clamp(sense.turn * S.Lead, -0.3, 0.3) -- a little farther than it has to
		local x, z = foot.rest.X, foot.rest.Z
		foot.from = { x = foot.x, z = foot.z, yaw = foot.yaw }
		foot.to = { x = x * math.cos(lead) + z * math.sin(lead) - x + foot.aimX, z = z * math.cos(lead) - x * math.sin(lead) - z + foot.aimZ, yaw = lead }
		foot.u = 0
		life.stepAt = life.t + S.Time + 0.03 + 0.12 * dice(life) * math.max(0, 1 - math.abs(sense.turn)) -- never like a clock
	end
	local a, b = feet[1], feet[2]
	go(life.hipX, (a.x + b.x) / 2, 13, 0.7, h)
	go(life.hipZ, (a.z + b.z) / 2, 13, 0.6, h)
	go(life.hipYaw, (a.yaw + b.yaw) / 2 * 0.7, 14, 0.75, h)
end

-- Its arms hang on it and come after, the heavy one late and far.
local function arms(life: Living, sense: Sense, push: number, h: number)
	local A = CFG.Arms
	local other = 0
	for _, arm in life.arms do if arm.heavy > 0 then other = math.max(0, math.abs(arm.out.x) + 0.5 * math.abs(arm.swing.x)) end end
	for _, arm in life.arms do
		local function of(pair: { number }): number return pair[1] + (pair[2] - pair[1]) * arm.heavy end
		local pull, damp, most = of(A.Pull), of(A.Damp), of(A.Most)
		go(arm.swing, math.clamp(-push * of(A.Start) - math.max(0, sense.pace) * of(A.Hang), -most, most), pull, damp, h)
		go(arm.out, math.min(most, math.abs(sense.turn) * of(A.Out) + (1 - arm.heavy) * other * A.Balance), pull, damp, h)
		go(arm.lag, math.clamp(-sense.turn * of(A.Lag), -most, most), pull, damp, h)
		go(arm.fore, arm.swing.x, pull * 1.3, damp, h)
	end
	local D = A.Drag
	life.moving += ((if sense.still then 0 else 1) - life.moving) * (1 - math.exp(-25 * h))
	go(life.drag, math.clamp((sense.pace - D.From) / D.Over, 0, 1), D.Pull, D.Damp, h)
	local G = CFG.Grip
	if life.t >= life.gripAt then
		life.gripTo = if life.gripTo > 0.3 then 0.1 * dice(life) else 0.4 + 0.6 * dice(life)
		life.gripAt = life.t + between(life, G.Every) * (if dice(life) < 0.3 then 0.25 else 1)
	end
	life.grip += (math.max(life.gripTo, math.min(1, other * 1.4)) - life.grip) * (1 - math.exp(-h / G.Time))
end

local function tick(life: Living, sense: Sense, h: number)
	life.t += h
	life.free += ((if sense.free then 1 else 0) - life.free) * (1 - math.exp(-CFG.Free * h))
	life.still += ((if sense.still then 1 else 0) - life.still) * (1 - math.exp(-5 * h))
	look(life, sense, h)
	-- a start and a stop, and the turn
	local push = math.clamp((sense.pace - life.was) / h, -60, 60)
	life.was += (sense.pace - life.was) * (1 - math.exp(-14 * h))
	local L, B, S, T = CFG.Lean, CFG.Bank, CFG.Side, CFG.Tail
	go(life.lean, math.clamp(push * L.Gain, -L.Most, L.Most), L.Pull, L.Damp, h)
	go(life.bank, math.clamp(sense.turn * (sense.pace * B.Gain + B.Turn), -B.Most, B.Most), B.Pull, B.Damp, h)
	steps(life, sense, h)
	arms(life, sense, push, h)
	-- its weight goes over; while it goes, the clip does that
	if life.t >= life.sideAt then
		life.sideTo = (if life.sideTo > 0 then -1 else 1) * (0.25 + 0.75 * dice(life))
		life.sideAt = life.t + between(life, S.Every)
	end
	go(life.side, life.sideTo * life.still, S.Pull, S.Damp, h)
	-- the tail, each joint after the one before it
	local n = #life.tail
	local before = math.clamp(-sense.turn * T.Gain, -T.Most, T.Most)
	local up = math.clamp(push * 0.006, -1, 1) * T.Up
	for i = 1, n do
		local pull = T.Pull[1] + (T.Pull[2] - T.Pull[1]) * (i - 1) / math.max(1, n - 1)
		local bend, lift = life.tails[i], life.lifts[i]
		go(bend, before, pull, T.Damp, h)
		go(lift, up, pull, T.Damp, h)
		before, up = bend.x, lift.x
	end
	life.flick += h
	if life.t >= life.flickAt then
		life.flick, life.flickWay = 0, if dice(life) < 0.5 then -1 else 1
		life.flickAt = life.t + (if dice(life) < 0.25 then 0.4 else between(life, CFG.Flick.Every)) -- now and then twice
	end
	-- out of breath after running
	local hard = math.clamp(math.abs(sense.pace) / 8, 0, 1)
	life.effort += (hard - life.effort) * (1 - math.exp(-h / (if hard > life.effort then 1.5 else 4)))
	local A = CFG.Breath
	life.breath = (life.breath + h / (A.Long + (A.Short - A.Long) * life.effort) * (0.85 + 0.3 * hash(math.floor(life.t * 0.4) + life.seed))) % 1
end

function KoboldLiving.step(life: Living, dt: number, sense: Sense)
	dt = math.min(dt, 0.1)
	local n = math.max(1, math.ceil(dt * 60 - 0.1))
	for _ = 1, n do tick(life, sense, dt / n) end
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

local function arc(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local long = axis.Magnitude
	return if long < 1e-6 then CFrame.identity else CFrame.fromAxisAngle(axis / long, math.atan2(long, a:Dot(b)))
end

-- The turns of thigh and shin that bring the ankle to its goal, the knee staying on its own side.
local function bend(a: Vector3, k: Vector3, w: Vector3, goal: Vector3): (CFrame, CFrame)
	local upper, lower = (k - a).Magnitude, (w - k).Magnitude
	local to = goal - a
	local far = math.clamp(to.Magnitude, math.abs(upper - lower) * 1.02 + 0.001, (upper + lower) * 0.998)
	local u = to.Unit
	local pole = (k - a) - u * (k - a):Dot(u)
	pole = if pole.Magnitude > 1e-3 then pole.Unit else Vector3.new(0, 0, -1)
	local along = (upper * upper + far * far - lower * lower) / (2 * far)
	local knee = a + u * along + pole * math.sqrt(math.max(upper * upper - along * along, 0))
	return arc(k - a, knee - a), arc(w - k, a + u * far - knee)
end

function KoboldLiving.draw(life: Living, pose: { [string]: CFrame })
	local w = life.free
	local bones = life.bones
	-- head, neck, chest
	for i, joint in CFG.Chain do
		local at, share = life.look[i], joint[2] :: number
		turn(pose, joint[1] :: string, at.nod * share * w, at.yaw * share * w, if i == 1 then at.roll * w else 0)
	end
	local air = math.sin(2 * math.pi * life.breath) * (CFG.Breath.Deep + (CFG.Breath.Pant - CFG.Breath.Deep) * life.effort)
	turn(pose, "Chest", air * w, 0, 0)
	turn(pose, "Neck1", -air * 0.8 * w, 0, 0)
	-- the body over its feet: what the hips do, the legs take back, so that no foot moves but by a step
	local hips = pose.Hips
	if hips then
		local at = bones.Hips.pivot
		local before = CFrame.new(at) * hips
		local lean, bank = -life.lean.x * w, -life.bank.x * w
		local side = life.side.x * CFG.Side.Studs * life.still * w
		local own = CFrame.Angles(0, life.hipYaw.x * w, 0) * CFrame.Angles(lean * 0.6, 0, -bank * 0.6 - side * 0.35)
		pose.Hips = own * hips.Rotation + hips.Position + Vector3.new(side + life.hipX.x * w, 0, life.hipZ.x * w)
		local after = CFrame.new(at) * (pose.Hips :: CFrame)
		for _, foot in life.feet do
			local one, two, three = "Thigh" .. foot.side, "Shin" .. foot.side, "Foot" .. foot.side
			local thigh, shin, last = pose[one], pose[two], pose[three]
			if not (thigh and shin and last) then continue end
			local a, b, c = bones[one].pivot, bones[two].pivot, bones[three].pivot
			local stands = before * CFrame.new(a - at) * thigh * CFrame.new(b - a) * shin * CFrame.new(c - b) * last -- where the clip has it
			local about = CFrame.Angles(0, foot.yaw * w, 0)
			local round = Vector3.new(foot.rest.X, 0, foot.rest.Z)
			local goal = about * (stands.Position - round) + round + Vector3.new(foot.x, CFG.Steps.High * math.sin(math.pi * math.min(foot.u, 1)), foot.z) * w
			local A = after * CFrame.new(a - at) * thigh
			local K = A * CFrame.new(b - a) * shin
			local W = K * (c - b)
			local r1, r2 = bend(A.Position, K.Position, W, goal)
			local first, second = r1 * A.Rotation, r2 * K.Rotation
			pose[one] = after.Rotation:Inverse() * first + thigh.Position
			pose[two] = first:Inverse() * second + shin.Position
			pose[three] = second:Inverse() * about * stands.Rotation + last.Position
		end
		turn(pose, "Waist", lean * 0.25, 0, -bank * 0.25 + side * 0.25)
		turn(pose, "Chest", lean * 0.15, 0, -bank * 0.15 + side * 0.2)
		turn(pose, "Neck1", -lean * 0.5, 0, bank * 0.4)
	end
	local heavy = life.heavy
	if heavy and hips then -- its claw is drawn along over the ground, and swings past when it stops
		local D, side = CFG.Arms.Drag, heavy.side
		local one, two = "Arm" .. side, "Fore" .. side
		local out = Vector3.new(if side == "L" then -1 else 1, 1, 1)
		local arm, fore = bones[one].pivot, bones[two].pivot
		local chest = hips.Rotation * (pose.Waist or CFrame.identity).Rotation * (pose.Chest or CFrame.identity).Rotation
		chest = (pose.Hips :: CFrame).Rotation * hips.Rotation:Inverse() * chest
		local much = math.clamp(life.drag.x, -0.2, 1.05) * w
		if life.moving < 0.05 or not life.hang then life.hang = { pose[one].Rotation, pose[two].Rotation }
		else -- it drags from where it hung, whatever the clip does with it
			local hang = life.hang :: { CFrame }
			pose[one] = pose[one].Rotation:Lerp(hang[1], life.moving * w) + pose[one].Position
			pose[two] = pose[two].Rotation:Lerp(hang[2], life.moving * w) + pose[two].Position
		end
		if math.abs(much) > 0.002 then
			local hop = CFrame.Angles(-math.abs(math.sin(life.t * 11)) * D.Hop * much, 0, 0)
			local first = chest:Inverse() * arc(fore - arm, D.Upper * out)
			pose[one] = pose[one].Rotation:Lerp(first, much) + pose[one].Position
			local second = (chest * pose[one].Rotation):Inverse() * hop * arc(heavy.tip - fore, D.Claw * out)
			pose[two] = pose[two].Rotation:Lerp(second, much) + pose[two].Position
		end
	end
	-- its arms
	for _, arm in life.arms do
		local m = w * (1 - 0.35 * (1 - arm.heavy) * (if bones["Fing" .. arm.side] then 0 else 1)) -- who holds something swings less
		local swing = if arm.heavy > 0 and arm.swing.x < 0 then arm.swing.x * (1 - math.clamp(life.drag.x, 0, 1)) else arm.swing.x -- what drags already hangs back
		turn(pose, "Arm" .. arm.side, swing * m, arm.lag.x * m, arm.way * math.max(0, arm.out.x) * m)
		turn(pose, "Fore" .. arm.side, (if swing == arm.swing.x then arm.fore.x else 0) * 0.5 * m, arm.lag.x * 0.4 * m, 0)
		if arm.heavy > 0 then turn(pose, "Chest", 0, (arm.lag.x * 0.6 - arm.way * arm.swing.x * 0.8) * CFG.Arms.Body * w, -arm.way * arm.out.x * CFG.Arms.Body * w) end
		if pose["Fing" .. arm.side] then
			turn(pose, "Hand" .. arm.side, (life.grip - 0.4) * 0.3 * w, 0, 0)
			turn(pose, "Fing" .. arm.side, life.grip * CFG.Grip.Open * w, 0, 0)
		end
	end
	-- the tail lives on under every clip
	local n = #life.tail
	local F = CFG.Flick
	for i, name in life.tail do
		local u = (life.flick - i / n * 0.16) / F.Long
		local flick = if u > 0 and u < 1 then math.sin(2 * math.pi * u) * (1 - u) * F.Most * (i / n) ^ 2 * life.flickWay * w else 0
		turn(pose, name, life.lifts[i].x, life.tails[i].x * (0.5 + 0.5 * w) + flick, 0)
	end
end

return KoboldLiving
