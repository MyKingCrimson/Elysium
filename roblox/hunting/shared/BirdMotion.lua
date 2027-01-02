--!strict
-- Purpose: how a bird to hunt moves, worked out from what it does: it walks and pecks, freezes when it hears you, and bursts away low over the grass on whirring wings.
-- Dependencies: BoneRig, MotionMath (the creature base).
-- Public: Kinds; new(parts, kind, seed) -> state; update(state, dt, input) -> pose, lift. The same input as BeastMotion, so BeastView can use either.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("BoneRig")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any

local V3, CF, ANG, rad, sin, cos, pi = Vector3.new, CFrame.new, CFrame.Angles, math.rad, math.sin, math.cos, math.pi
local M = {}
M.Kinds = {
	Grouse = { -- studs as it was sculpted, a little over twice as large as it lives
		stride = 1.5, duty = 0.6, lift = 0.3, apart = 0.16, -- its steps; apart: one foot before the other when it stands
		fly = { 13, 7 }, high = 3.4, beat = 8.5, -- from what speed it flies and over how much; how high over the grass; wing beats a second
		burst = 1.3, glide = 0.75, -- seconds on beating wings, then on still ones
		peck = 0.62, flat = 0.62, fall = 30, -- seconds from peck to peck; how high it lies on its side; studs a second, squared
	},
}
local HABITS = { { "ruffle", 1.1 }, { "preen", 2.6 }, { "stretch", 1.9 }, { "ruffle", 1.1 } } -- what it does unasked, and how long
local LEG = { "Thigh", "Shin", "Hock", "Foot" }
local KNEE = ANG(rad(72), 0, 0) -- a bird's knee bends ahead, its ankle back

export type State = any
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], seed = seed, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, beat = 0, air = 0, up = 0, lies = 0, actAt = seed * 7.3 % 20 + 2, feet = {} }
	for _, s in { "L", "R" } do
		local foot, hock = parts["Foot" .. s].pivot, parts["Hock" .. s].pivot
		st.feet[s] = { home = foot, shank = hock - foot, fold = {}, chain = { "Thigh" .. s, "Shin" .. s, "Hock" .. s } }
	end
	return st
end

local function mix(a: number, b: number, u: number): number return a + (b - a) * u end

-- 0 on the ground .. 1 in the air; how high it is over the ground, and how hard its wings beat
local function flight(st: any, K: any, dt: number, v: number, dead: number): (number, number, number)
	local rig = st.rig
	if dead > 0 then -- it drops as a stone does
		st.down = (st.down or 0) + K.fall * dt
		st.up = math.max(0, st.up - st.down * dt)
		if st.up == 0 then st.lies += dt end -- counts from where it strikes the grass
		return RIG.soft(rig, "air", if st.up > 0 then 1 else 0, 14, dt), st.up, RIG.soft(rig, "beats", 0, 14, dt)
	end
	local goal = if st.sprung and st.sprung < 0.12 then 0 elseif st.sprung and st.sprung < 0.6 then 1 else MM.smooth((v - K.fly[1]) / K.fly[2])
	local air = RIG.soft(rig, "air", goal, if goal > 0.5 then 11 else 6, dt)
	st.air = if air > 0.3 then st.air + dt else 0
	st.up = K.high * air * (1 + 0.08 * sin(st.t * 2.1))
	local round = K.burst + K.glide
	local beats = if st.air < K.burst * 1.4 or goal < 0.9 or (st.air + st.seed) % round < K.burst then 1 else 0 -- it bursts up, then beats and glides in turn
	return air, st.up, RIG.soft(rig, "beats", beats * MM.smooth(air * 4), 14, dt)
end

local function wings(st: any, K: any, dt: number, air: number, beats: number, dead: number, turn: number, startled: number)
	local rig = st.rig
	st.beat = (st.beat + dt * K.beat * (0.85 + 0.15 * beats)) % 1
	local open = RIG.soft(rig, "open", if dead > 0 then 0.5 * air + 0.3 * MM.swell(st.lies, 0, 0.12, 0.25, 0.9) + 0.12 else math.max(MM.smooth(air * 5), startled), if dead > 0 then 14 else 26, dt)
	local stroke = sin(st.beat * 2 * pi)
	local gone = MM.between(dead, 0, 0.22)
	for name, s in { L = -1, R = 1 } do
		local open = math.min(1, open * (if s == st.fell then 1 + 0.5 * gone else 1 - MM.between(st.lies, 0, 0.14)) + (if st.reaches == s then st.reach else 0)) -- falling, the upper wing trails; stretching, only one opens
		local raise = mix(-6, 24 + 46 * stroke, beats) + turn * s * 12 + (50 * air - 10) * gone -- gliding, they hang a little below the line of the back
		local tip = mix(-14, 30 * cos(st.beat * 2 * pi) - 4, beats) -- the hand comes after the arm
		RIG.place(rig, "WingA" .. name, ANG(0, 0, rad(s * raise * open)) * ANG(0, rad(-s * mix(90, 4 - 14 * (1 - beats), open)), 0) * ANG(rad(10 * stroke * beats * open), 0, 0))
		RIG.place(rig, "WingB" .. name, ANG(0, 0, rad(s * mix(177, tip, open))))
	end
end

function M.update(st: State, dt: number, input: any): ({ [string]: CFrame }, CFrame)
	local rig, K = st.rig, st.kind
	local S = RIG.soft
	st.t += dt
	local dead = input.dead or 0
	local v = S(rig, "v", if dead > 0 then 0 else input.speed, 10, dt)
	local at = input.at :: CFrame
	-- it bursts off: down into both legs, and out of them; while it gathers, its body stays where it is
	if dead == 0 and not st.sprung and v < 4 and input.speed > K.fly[1] then st.sprung, st.stays = 0, 0
	elseif st.sprung and st.sprung > 1 and (v < 2 or st.air == 0) then st.sprung = nil end
	if st.sprung then st.sprung += dt end
	local sprung = st.sprung or 9
	st.hand_ = -(st.hand or 1) -- + turns to its left, a hand of 1 is its right
	if sprung < 0.14 then st.stays = math.min(st.stays + input.speed * dt, 1.6) end
	local behind = if sprung < 0.7 then st.stays * (1 - MM.between(sprung, 0.12, 0.66)) else 0
	local crouch, push = MM.swell(sprung, 0, 0.1, 0.12, 0.2), MM.swell(sprung, 0.11, 0.19, 0.22, 0.42)
	local air, up, beats = flight(st, K, dt, v, dead)
	-- it comes down: breast up, wings against the air, feet ahead; its legs take the weight
	local brakes = S(rig, "brakes", if dead == 0 and st.air > 0.6 and input.speed < K.fly[1] then 1 else 0, 9, dt) * air
	if dead == 0 and st.was and air < 0.12 then st.landed = 0 end
	st.was = air > 0.12 and dead == 0
	if st.landed then st.landed += dt end
	local sinks = if st.landed then MM.swell(st.landed, 0, 0.12, 0.16, 0.6) else 0
	beats = math.max(beats, brakes)
	local ahead = at.LookVector
	local turn = if st.ahead and dt > 0 then math.clamp((st.ahead:Cross(ahead)).Y / dt, -4, 4) else 0 -- + to its left
	st.ahead = ahead
	turn = S(rig, "turn", turn, 8, dt)
	local going = math.clamp(v / 2.5, 0, 1) * (1 - air)

	-- its steps: each foot stays where it is set while the body goes over it
	local pace = math.max(v / K.stride, math.abs(turn) * 0.5) * (1 - air)
	st.phase = (st.phase + math.min(pace, 8) * dt) % 1
	local walk = math.max(going, math.min(math.abs(turn) * 0.4, 1) * (1 - air))

	local mood = if dead > 0 then nil else input.mood
	local alarm = mood == "rise" or mood == "listen"
	local high = S(rig, "high", if alarm then 1 else 0, 15, dt)
	local calm = (1 - going) * (1 - air) * (1 - high) * (if dead > 0 then 0 else 1)
	-- it pecks: a few quick ones, then a look around
	local bout = math.floor(st.t / (K.peck * 5))
	local n = math.floor(st.t / K.peck) % 5
	-- what it does unasked
	local act, w = nil, 0
	if st.act then
		st.acted += dt * (if calm > 0.6 then 1 else 4)
		local u = st.acted / st.act[2]
		if u >= 1 then st.act, st.actAt = nil, st.t + 2.5 + 6 * MM.chance(st.t) else act, w = st.act[1], MM.smooth(u / 0.25) * (1 - MM.smooth((u - 0.7) / 0.3)) end
	elseif calm > 0.9 and mood ~= "feed" and v < 0.5 and st.t > st.actAt then
		st.act, st.acted, st.hand = HABITS[1 + math.floor(MM.chance(st.t * 3.7) * #HABITS) % #HABITS], 0, if MM.chance(st.t * 5.1) > 0.5 then 1 else -1
	end
	local ruffle, preen = if act == "ruffle" then w else 0, if act == "preen" then w else 0
	st.reach, st.reaches = if act == "stretch" then 0.62 * w else 0, st.hand
	local stretch = if act == "stretch" then w else 0
	local shiver = ruffle * sin(st.t * 34)
	local wants = act == nil and mood == "feed" and n < 3 or act == nil and mood == nil and n < 2 and MM.chance(bout * 1.7 + st.seed) < 0.35
	local down = S(rig, "down", if wants and v < 1.5 and dead == 0 then 1 else 0, 9, dt)
	local peck = down * math.max(0, sin((st.t / K.peck % 1) * 2 * pi)) ^ 2
	-- it looks with its whole head, in jerks
	local glance = (MM.chance(math.floor(st.t / 0.8) * 1.9 + st.seed) - 0.5) * 110 * (1 - down) * (1 - air) * (1 - high * 0.75)
	if alarm and input.look then
		local far = math.deg(math.atan2(-input.look.X, -input.look.Z))
		glance += math.clamp(far + (if far > 0 then -55 else 55), -95, 95) * high -- a bird looks at you with one eye, from the side
	end
	local yaw = S(rig, "yaw", if dead > 0 then 0 else glance, 24, dt)
	local startled = if input.hurt and dead == 0 then MM.swell(input.hurt, 0, 0.08, 0.3, 0.55) else 0

	-- the body
	local roll, limp, drops, hops, lies = 0, 0, 0, 0, st.lies
	if dead > 0 then -- its breast strikes first and lifts once, it rolls over its wing, its head comes down last
		st.fell = st.fell or input.fall or (if st.seed % 2 < 1 then 1 else -1)
		roll = MM.between(lies, 0.08, 0.52) - 0.06 * MM.swell(lies, 0.52, 0.62, 0.64, 0.9)
		limp = MM.between(dead, 0, 0.3)
		drops = MM.between(lies, 0.34, 0.68) - 0.18 * MM.swell(lies, 0.66, 0.76, 0.78, 0.98)
		hops = 0.28 * MM.swell(lies, 0.05, 0.17, 0.19, 0.34)
	end
	local side = st.fell or 1
	local rush = if st.air > 0 then math.exp(-st.air * 3) else 0 -- breast up as it bursts away
	local nose = S(rig, "nose", air * (4 + 34 * rush) - 16 * down - peck * 16 + 12 * high + 30 * brakes + 16 * crouch + 14 * push - 9 * sinks - 14 * startled - 10 * stretch - (26 * air + 12 * (1 - roll)) * limp, 13, dt)
	local bob = sin(st.phase * 4 * pi) * 0.05 * going - sin(st.beat * 2 * pi) * 0.16 * beats * air
	local sit = (0.1 * down + 0.06 * (1 - going) * (1 - high)) * (1 - limp) + 0.27 * crouch + 0.22 * sinks + 0.2 * startled - 0.12 * push + (if dead > 0 then 0.5 * (1 - air) * (1 - roll) * MM.between(dead, 0, 0.28) else 0) -- its legs give first
	local hip = rig.parts.Hips.pivot
	local spin = if dead > 0 then (1 - MM.smooth(lies / 0.3)) * math.min(st.up, 1) * 40 * sin(dead * 11) * MM.between(dead, 0, 0.15) else 0
	local lift = CF(0, up + hops, behind) * ANG(0, 0, rad(math.clamp(turn * v * 0.7, -38, 38) * air + spin)) * CF(0, K.flat * roll, 0) * ANG(0, 0, rad(82 * roll * side)) * CF(0, -hip.Y * roll, 0)
	local breath = sin(st.t * 3.3) * (if dead > 0 then 0 else 1)
	local weight = S(rig, "weight", (MM.chance(math.floor(st.t / 3.1) + st.seed) - 0.5) * 2 * calm, 4, dt) -- over one leg, over the other
	RIG.place(rig, "Hips", CF(0.1 * weight, bob - sit, 0) * ANG(rad(nose), rad(5 * sin(st.phase * 2 * pi) * going), rad(sin(st.phase * 2 * pi) * 9 * going + 5 * weight + 7 * shiver)))
	RIG.place(rig, "Chest", ANG(rad(breath * 2.2 - 6 * air + 6 * preen), rad(-5 * sin(st.phase * 2 * pi) * going), rad(-6 * sin(st.phase * 2 * pi - 0.7) * going - 8 * shiver)))
	-- the head stays where it is in the world while the body walks on, then it jumps ahead
	local nod = (st.phase * 2) % 1
	local held = (if nod < 0.7 then 0.5 - nod / 0.7 else (nod - 0.7) / 0.3 - 0.5) * going
	RIG.place(rig, "Neck", CF(0, 0, -held * 0.24) * ANG(rad(-46 * down - 22 * peck + 13 * high - 34 * air + 26 * brakes - 24 * crouch - 12 * sinks + 20 * ruffle - 26 * limp * (1 - drops) - 52 * drops - 20 * preen), rad(yaw * 0.3 * (1 - preen) + st.hand_ * 62 * preen), rad(side * 34 * drops)))
	RIG.place(rig, "Neck2", CF(0, 0.12 * high, -held * 0.12) * ANG(rad(-44 * down - 12 * peck + 6 * high - 12 * air + 8 * brakes - 30 * limp * (1 - drops) - 6 * drops - 34 * preen - 9 * preen * sin(st.t * 15)), rad(yaw * 0.3 * (1 - preen) + st.hand_ * 58 * preen), rad(side * 20 * drops)))
	RIG.place(rig, "Head", ANG(rad(18 * down + 10 * peck - 16 * high + 40 * air - 30 * brakes - nose * (1 - down) * 0.6 * (1 - limp) + 22 * crouch + 34 * drops - 24 * preen), rad(yaw * 0.4 * (1 - preen) + st.hand_ * 30 * preen), rad(sin(st.t * 1.3 + st.seed) * 7 * calm + 16 * shiver + side * 10 * drops)))
	local fan = S(rig, "fan", if dead > 0 then 0.25 else math.max(air, 0.5 * high, 0.9 * ruffle, 0.7 * stretch, brakes * 1.4), 10, dt)
	local flick = calm * math.max(0, sin(st.t * 1.7 + st.seed)) ^ 12 * sin(st.t * 26)
	RIG.place(rig, "Tail", ANG(rad(-10 * high - 24 * rush * air + 6 * flick - 8 * down + 10 * limp - 26 * brakes), rad(-turn * 6 * air + 14 * shiver - 7 * sin(st.phase * 2 * pi - 1.2) * going), 0))
	for name, s in { L = -1, R = 1 } do RIG.place(rig, "Tail" .. name, ANG(0, rad(s * (14 * fan - 6)), rad(-s * 5 * fan))) end
	wings(st, K, dt, air, beats, dead, turn * air, startled)

	-- the legs: on the ground, drawn up under it in the air, loose when it is down
	local inv = lift:Inverse()
	for name, f in st.feet do
		local s = if name == "L" then -1 else 1
		local p = (st.phase + (if s > 0 then 0.5 else 0)) % 1
		local reach = math.min(v / math.max(pace, 0.01), K.stride) * (1 - air) * (1 - MM.swell(sprung, 0, 0.08, 0.6, 0.9))
		local z, y = 0, 0
		if p < K.duty then z = (p / K.duty - 0.5) * K.duty * reach else
			local u = (p - K.duty) / (1 - K.duty)
			z, y = (0.5 - MM.smooth(u)) * K.duty * reach, K.lift * sin(pi * u) * walk * (1 - crouch)
		end
		z += s * K.apart * (1 - going) * (1 - air)
		local ground = if input.ground and air < 0.05 and dead == 0 then math.clamp(input.ground((at * CF(f.home.X, 0, f.home.Z + z)).Position) - at.Y, -0.5, 0.5) else 0
		ground = S(rig, "ground" .. name, ground, 12, dt)
		local held = behind + math.max(0, 0.3 * brakes) -- it stands where the body is; before it lands, the feet come ahead
		local foot = inv * V3(f.home.X, f.home.Y + y + ground + math.max(0, up - 0.12), f.home.Z + z + behind - (held - behind))
		local away = S(rig, "tuck", if dead > 0 then math.max(MM.smooth(roll * 1.4 + air), MM.between(dead, 0, 0.22)) else MM.smooth(air * 1.6 - 0.25) * (1 - brakes), 11, dt)
		local way = ANG(rad(-30 * (y / K.lift) + 12 * brakes), 0, 0)
		RIG.hold(rig, f.chain, 1, 2, 3, foot + way * f.shank, way, 0, KNEE)
		RIG.stand(rig, "Foot" .. name, way)
		if away > 0.001 then -- between standing and drawn up each joint turns its own way: no leg ever snaps over
			local loose = if dead > 0 then (if s == side then 12 else -6) + 7 * (1 - roll) * sin(dead * 17 + s) else 0
			for n, a in { Thigh = 24 + loose, Shin = -48 + loose, Hock = -20, Foot = -38 } do f.fold[n] = ANG(rad(a), 0, 0) end
			for _, n in LEG do RIG.place(rig, n .. name, rig.pose[n .. name]:Lerp(f.fold[n], away)) end
		end
	end
	return rig.pose, lift
end

return M
