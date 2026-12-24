--!strict
-- Purpose: attacks of creatures moved by code as one flowing line: they build up without ever standing still, whip through, swing past and settle. Maths only.
-- Dependencies: none.
-- Public: StrikeFlow.between(p0, p1, p2, p3, h0, h1, h2, u) -> number; at(keys, frame, column) -> number; build(u), drawn(frame, from, strike, hit) -> 0 to 1; way(keys, shapes, idle, frame, piece) -> Vector3; shape(list) -> Shape; above(line, long, from, floor).
--
-- keys: rows sorted by frame. Between them runs one curve without corners that never goes past a key by itself: to overshoot, write a key for it.
-- A limb plays its keys piece by piece, each a little later than the one before: that is what makes it a whip.
local StrikeFlow = {}

export type Shape = { Vector3 }
export type ArmKey = { at: number, to: string? } -- to: a shape; nil: wherever the limb would be without an attack

-- How steep the curve is at a key, from the slopes before and after it over `h0` and `h1` frames.
local function steep(d0: number, d1: number, h0: number, h1: number): number
	if d0 * d1 <= 0 then return 0 end -- it turns round here
	local a, b = 2 * h1 + h0, h1 + 2 * h0
	return (a + b) / (a / d0 + b / d1)
end

-- From p1 to p2, on the way from p0 and to p3; h0, h1, h2: the frames between them; u: 0 to 1 between the middle two.
function StrikeFlow.between(p0: number, p1: number, p2: number, p3: number, h0: number, h1: number, h2: number, u: number): number
	local d = (p2 - p1) / h1
	local into = if h0 > 0 then steep((p1 - p0) / h0, d, h0, h1) else 0
	local out = if h2 > 0 then steep(d, (p3 - p2) / h2, h1, h2) else 0
	local v = u * u * (3 - 2 * u)
	return p1 + (p2 - p1) * v + h1 * u * (1 - u) * (into * (1 - u) - out * u)
end

-- How far a wind-up is, u from 0 to 1: soon under way, then slower and slower, and never still before the end.
function StrikeFlow.build(u: number): number
	return 1 - (1 - math.clamp(u, 0, 1) ^ 1.4) ^ 1.5
end

-- The same from frame to frame, and gone again with the strike: `from` it starts, at `strike` it is full, at `hit` over.
function StrikeFlow.drawn(frame: number, from: number, strike: number, hit: number): number
	local u = math.clamp((frame - strike) / (hit - strike), 0, 1)
	return StrikeFlow.build((frame - from) / (strike - from)) * (1 - u * u * (3 - 2 * u))
end

-- A column of numbers in the keys ({ frame, a, b, ... }) at a frame.
function StrikeFlow.at(keys: { { number } }, frame: number, column: number): number
	local last = #keys
	if frame <= keys[1][1] then return keys[1][column] end
	if frame >= keys[last][1] then return keys[last][column] end
	local i = 1
	while frame >= keys[i + 1][1] do i += 1 end
	local a, b, c, d = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, last)]
	return StrikeFlow.between(a[column], b[column], c[column], d[column], b[1] - a[1], c[1] - b[1], d[1] - c[1], (frame - b[1]) / (c[1] - b[1]))
end

-- Where piece `k` of a limb points at a frame.
function StrikeFlow.way(keys: { ArmKey }, shapes: { [string]: Shape }, idle: Vector3, frame: number, k: number): Vector3
	local last = #keys
	if frame <= keys[1].at or frame >= keys[last].at then
		local to = if frame <= keys[1].at then keys[1].to else keys[last].to
		return if to then shapes[to][k] else idle
	end
	local i = 1
	while frame >= keys[i + 1].at do i += 1 end
	local ka, kb, kc, kd = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, last)]
	local a, b = if ka.to then shapes[ka.to][k] else idle, if kb.to then shapes[kb.to][k] else idle
	local c, d = if kc.to then shapes[kc.to][k] else idle, if kd.to then shapes[kd.to][k] else idle
	local h0, h1, h2 = kb.at - ka.at, kc.at - kb.at, kd.at - kc.at
	local u = (frame - kb.at) / h1
	return Vector3.new(StrikeFlow.between(a.X, b.X, c.X, d.X, h0, h1, h2, u), StrikeFlow.between(a.Y, b.Y, c.Y, d.Y, h0, h1, h2, u), StrikeFlow.between(a.Z, b.Z, c.Z, d.Z, h0, h1, h2, u)).Unit
end

function StrikeFlow.shape(list: { { number } }): Shape
	local out = {}
	for i, v in list do out[i] = Vector3.new(v[1], v[2], v[3]).Unit end
	return out
end

-- Keeps a limb over the ground without a corner in its way: all of it lifts, its end the most. `line`: where its pieces point; `long`: their lengths; `from`: height of its joint.
function StrikeFlow.above(line: { Vector3 }, long: { number }, from: number, floor: number)
	for _ = 1, 3 do
		local y, least, far = from, math.huge, 0
		for k, way in line do
			y += way.Y * long[k]
			far += long[k]
			least = math.min(least, y)
		end
		local under = floor + 0.25 - least
		if under < -1 then return end
		local up = math.log(1 + math.exp(5 * under)) / 5
		for k, way in line do line[k] = (way + Vector3.new(0, 1.7 * up / far * k / #line, 0)).Unit end
	end
end

return StrikeFlow
