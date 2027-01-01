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
local KNEE = ANG(rad(72), 0, 0) -- a bird's knee bends ahead, its ankle back

export type State = any
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], seed = seed, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, beat = 0, air = 0, up = 0, feet = {} }
	for _, s in { "L", "R" } do
		local foot, hock = parts["Foot" .. s].pivot, parts["Hock" .. s].pivot
		st.feet[s] = { home = foot, shank = hock - foot, chain = { "Thigh" .. s, "Shin" .. s, "Hock" .. s } }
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
		return st.up > 0 and 1 or 0, st.up, 0
	end
	local goal = MM.smooth((v - K.fly[1]) / K.fly[2])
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
	local open = RIG.soft(rig, "open", if dead > 0 then 0.16 * (1 - MM.between(dead, 0.5, 1.1)) else math.max(MM.smooth(air * 5), startled), 26, dt)
	local stroke = sin(st.beat * 2 * pi)
	for name, s in { L = -1, R = 1 } do
		local raise = mix(-6, 24 + 46 * stroke, beats) + turn * s * 12 -- gliding, they hang a little below the line of the back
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
	local air, up, beats = flight(st, K, dt, v, dead)
	local ahead = at.LookVector
	local turn = if st.ahead and dt > 0 then math.clamp((st.ahead:Cross(ahead)).Y / dt, -4, 4) else 0 -- + to its left
	st.ahead = ahead
	turn = S(rig, "turn", turn, 8, dt)
	local going = math.clamp(v / 2.5, 0, 1) * (1 - air)

	-- its steps: each foot stays where it is set while the body goes over it
	local pace = math.max(v / K.stride, math.abs(turn) * 0.5) * (1 - air)
	st.phase = (st.phase + math.min(pace, 7) * dt) % 1
	local walk = math.max(going, math.min(math.abs(turn) * 0.4, 1) * (1 - air))

	local mood = if dead > 0 then nil else input.mood
	local alarm = mood == "rise" or mood == "listen"
	local high = S(rig, "high", if alarm then 1 else 0, 15, dt)
	local calm = (1 - going) * (1 - air) * (1 - high) * (if dead > 0 then 0 else 1)
	-- it pecks: a few quick ones, then a look around
	local bout = math.floor(st.t / (K.peck * 5))
	local n = math.floor(st.t / K.peck) % 5
	local wants = mood == "feed" and n < 3 or mood == nil and n < 2 and MM.chance(bout * 1.7 + st.seed) < 0.35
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
	local roll, limp = 0, 0
	if dead > 0 then
		roll = MM.between(dead, 0.1, 0.5) - 0.06 * MM.swell(dead, 0.5, 0.6, 0.6, 0.85)
		limp = MM.between(dead, 0.1, 0.8)
	end
	local rush = if st.air > 0 then math.exp(-st.air * 3) else 0 -- breast up as it bursts away
	local nose = S(rig, "nose", air * (4 + 34 * rush) - 16 * down - peck * 16 + 12 * high - 7 * (input.speed < v - 3 and air or 0), 13, dt)
	local bob = sin(st.phase * 4 * pi) * 0.05 * going - sin(st.beat * 2 * pi) * 0.16 * beats * air
	local sit = (0.1 * down + 0.06 * (1 - going) * (1 - high)) * (1 - limp)
	local hip = rig.parts.Hips.pivot
	local lift = CF(0, up, 0) * ANG(0, 0, rad(math.clamp(turn * v * 0.7, -38, 38) * air)) * CF(0, K.flat * roll, 0) * ANG(0, 0, rad(82 * roll)) * CF(0, -hip.Y * roll, 0)
	local breath = sin(st.t * 3.3) * (if dead > 0 then 0 else 1)
	RIG.place(rig, "Hips", CF(0, bob - sit, 0) * ANG(rad(nose), 0, rad(sin(st.phase * 2 * pi) * 5 * going)))
	RIG.place(rig, "Chest", ANG(rad(breath * 0.8 - 6 * air), 0, 0))
	-- the head stays where it is in the world while the body walks on, then it jumps ahead
	local nod = (st.phase * 2) % 1
	local held = (if nod < 0.7 then 0.5 - nod / 0.7 else (nod - 0.7) / 0.3 - 0.5) * going
	RIG.place(rig, "Neck", CF(0, 0, -held * 0.24) * ANG(rad(-46 * down - 22 * peck + 13 * high - 34 * air - 40 * limp), rad(yaw * 0.3), 0))
	RIG.place(rig, "Neck2", CF(0, 0.12 * high, -held * 0.12) * ANG(rad(-44 * down - 12 * peck + 6 * high - 12 * air - 34 * limp), rad(yaw * 0.3), 0))
	RIG.place(rig, "Head", ANG(rad(18 * down + 10 * peck - 16 * high + 40 * air - nose * (1 - down) * 0.6 + 20 * limp), rad(yaw * 0.4), rad(sin(st.t * 1.3 + st.seed) * 7 * calm + 24 * limp)))
	local fan = S(rig, "fan", if dead > 0 then 0.25 else math.max(air, 0.5 * high), 10, dt)
	local flick = calm * math.max(0, sin(st.t * 1.7 + st.seed)) ^ 12 * sin(st.t * 26)
	RIG.place(rig, "Tail", ANG(rad(-10 * high - 24 * rush * air + 6 * flick - 8 * down + 10 * limp), rad(-turn * 6 * air), 0))
	for name, s in { L = -1, R = 1 } do RIG.place(rig, "Tail" .. name, ANG(0, rad(s * (14 * fan - 6)), rad(-s * 5 * fan))) end
	wings(st, K, dt, air, beats, dead, turn * air, startled)

	-- the legs: on the ground, drawn up under it in the air, loose when it is down
	local inv = lift:Inverse()
	for name, f in st.feet do
		local s = if name == "L" then -1 else 1
		local p = (st.phase + (if s > 0 then 0.5 else 0)) % 1
		local reach = math.min(v / math.max(pace, 0.01), K.stride) * (1 - air)
		local z, y = 0, 0
		if p < K.duty then z = (p / K.duty - 0.5) * K.duty * reach else
			local u = (p - K.duty) / (1 - K.duty)
			z, y = (0.5 - MM.smooth(u)) * K.duty * reach, K.lift * sin(pi * u) * walk
		end
		z += s * K.apart * (1 - going) * (1 - air)
		local ground = if input.ground and air < 0.05 and dead == 0 then math.clamp(input.ground((at * CF(f.home.X, 0, f.home.Z + z)).Position) - at.Y, -0.5, 0.5) else 0
		ground = S(rig, "ground" .. name, ground, 12, dt)
		local foot = inv * V3(f.home.X, f.home.Y + y + ground, f.home.Z + z)
		local away = S(rig, "tuck", if dead > 0 then 1 else MM.smooth(air * 2), 12, dt)
		foot = foot:Lerp(rig.world.Hips * (V3(f.home.X * 0.8, 0.75, f.home.Z + 0.75 + 0.1 * s * limp) - hip), away)
		local way = ANG(rad(-50 * away - 30 * (y / K.lift)), 0, 0)
		RIG.hold(rig, f.chain, 1, 2, 3, foot + way * f.shank, way, 0, KNEE)
		RIG.stand(rig, "Foot" .. name, way * ANG(rad(-35 * away), 0, 0))
	end
	return rig.pose, lift
end

return M
