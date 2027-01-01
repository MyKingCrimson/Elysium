--!strict
-- Purpose: what keeps a kobold alive on top of its clips: its head snaps round like a lizard's and neck and chest come after, its tail trails behind every turn, it leans into a start and rocks back at a stop, its weight goes from foot to foot, it pants after running.
-- Dependencies: none (maths only). Seen by this client alone.
-- Public: new(bones, seed) -> Living (bones: its rig); step(living, dt, sense) (sense: yaw, nod to whom it looks at, or nil; pace, studs a second; turn, radians a second; still: it stands; free: no clip has the word); draw(living, pose, size).
local KoboldLiving = {}

type Bones = { [string]: { parent: string?, pivot: Vector3 } }
export type Sense = { yaw: number?, nod: number?, pace: number, turn: number, still: boolean, free: boolean }
type Spring = { x: number, v: number }
export type Living = {
	bones: Bones, seed: number, t: number, throws: number, tail: { string }, free: number, still: number, was: number, effort: number, breath: number,
	look: { { yaw: number, nod: number, roll: number } }, to: { yaw: number, nod: number, roll: number }, lookAt: number, seen: boolean, had: number, hadNod: number,
	lean: Spring, bank: Spring, side: Spring, sideTo: number, sideAt: number, tails: { Spring }, lifts: { Spring }, flick: number, flickAt: number, flickWay: number,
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
	Tail = { Gain = 0.085, Pull = { 9.5, 4.6 }, Damp = 0.38, Most = 0.34, Up = 0.05 }, -- how far a turn leaves each joint behind; root and tip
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

function KoboldLiving.new(bones: Bones, seed: number): Living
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
	-- the body over its feet: what the hips do, the legs take back, so that no foot moves
	local hips = pose.Hips
	if hips then
		local lean, bank = -life.lean.x * w, -life.bank.x * w
		local side = life.side.x * CFG.Side.Studs * life.still * w
		local tip = CFrame.Angles(lean * 0.6, 0, -bank * 0.6 - side * 0.35)
		pose.Hips = tip * hips.Rotation + hips.Position + Vector3.new(side, 0, 0)
		local after = (pose.Hips :: CFrame).Rotation:Inverse()
		for _, leg in { "L", "R" } do
			local thigh, shin, foot = pose["Thigh" .. leg], pose["Shin" .. leg], pose["Foot" .. leg]
			if not (thigh and shin and foot) then continue end
			local long = bones["Thigh" .. leg].pivot.Y - bones["Foot" .. leg].pivot.Y
			local swing = CFrame.Angles(0, 0, -side / long) -- it slants the leg back to where the foot stands
			local ground = hips.Rotation * thigh.Rotation * shin.Rotation * foot.Rotation
			local now = after * swing * hips.Rotation * thigh.Rotation
			pose["Thigh" .. leg] = now + thigh.Position
			pose["Foot" .. leg] = ((pose.Hips :: CFrame).Rotation * now * shin.Rotation):Inverse() * ground + foot.Position
		end
		turn(pose, "Waist", lean * 0.25, 0, -bank * 0.25 + side * 0.25)
		turn(pose, "Chest", lean * 0.15, 0, -bank * 0.15 + side * 0.2)
		turn(pose, "Neck1", -lean * 0.5, 0, bank * 0.4)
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
