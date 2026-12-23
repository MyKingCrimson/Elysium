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
