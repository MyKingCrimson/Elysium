--!strict
-- Purpose: the sums and rules of the mines that need no world: is a point inside, who may open what, where a ride is, how a piece stands.
-- Dependencies: none, so it is tested outside Studio (offline-tests).
-- Public: lean, tilt, onStone, lift, inside, bounds, canOpen, rideTime, rideAt, along, nearestOn, pathLength, slab, frameAt, tune

export type Box = { number } -- x, y, z, size x, size y, size z (corner first)
export type Work = {
	id: string, pieces: { string }?, open: number?, saved: boolean?,
	need: { tier: number?, level: number? }?, once: boolean?, both: boolean?,
}

local R = {}

-- boxes come as one flat list of numbers, six for each box
function R.inside(flat: { number }, x: number, y: number, z: number): boolean
	for i = 1, #flat, 6 do
		local dx, dy, dz = x - flat[i], y - flat[i + 1], z - flat[i + 2]
		if dx >= 0 and dy >= 0 and dz >= 0 and dx < flat[i + 3] and dy < flat[i + 4] and dz < flat[i + 5] then return true end
	end
	return false
end

function R.bounds(flat: { number }): ({ number }, { number })
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i = 1, #flat, 6 do
		for k = 0, 2 do
			lo[k + 1] = math.min(lo[k + 1], flat[i + k])
			hi[k + 1] = math.max(hi[k + 1], flat[i + k] + flat[i + k + 3])
		end
	end
	return lo, hi
end

-- side: "far" (where a shortcut is opened for the first time) or "near"
function R.canOpen(work: Work, side: string, saved: boolean, level: number, tier: number): (boolean, string?)
	if side == "near" and not saved and not work.both then return false, "It is closed from the other side." end
	if work.once and saved then return false, "You have taken yours. It will not give twice." end
	local need = work.need
	if need and not (saved and work.saved) then
		if need.level and level < need.level then return false, ("You need Mining %d for this."):format(need.level) end
		if need.tier and tier < need.tier then return false, tier == 0 and "You need a pickaxe for this." or "Your pickaxe is too soft for this." end
	end
	return true, nil
end

-- a ride speeds up, runs, slows down: seconds it takes, and how far along it is after t seconds
function R.rideTime(length: number, speed: number, ramp: number): number
	local d = speed * speed / ramp
	if length < d then return 2 * math.sqrt(length / ramp) end
	return length / speed + speed / ramp
end

function R.rideAt(t: number, length: number, speed: number, ramp: number): number
	local whole = R.rideTime(length, speed, ramp)
	if t <= 0 then return 0 elseif t >= whole then return length end
	local up = math.min(speed / ramp, whole / 2)
	if t < up then return ramp * t * t / 2 end
	if t > whole - up then return length - ramp * (whole - t) ^ 2 / 2 end
	return ramp * up * up / 2 + ramp * up * (t - up)
end

function R.pathLength(path: { { number } }, from: number, to: number): number
	local s = 0
	for i = from, to - 1 do
		local a, b = path[i], path[i + 1]
		s += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	return s
end

-- the place s studs after point `from` on the way to point `to` (either may be the larger)
function R.along(path: { { number } }, from: number, to: number, s: number): (number, number, number)
	local step = to >= from and 1 or -1
	local i = from
	while i ~= to do
		local a, b = path[i], path[i + step]
		local d = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
		if s <= d and d > 0 then
			local u = s / d
			return a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
		end
		s -= d
		i += step
	end
	local e = path[to]
	return e[1], e[2], e[3]
end

-- how far along a path a point is (studs from its start)
function R.nearestOn(path: { { number } }, x: number, y: number, z: number): number
	local best, at, run = math.huge, 0, 0
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local len2 = dx * dx + dy * dy + dz * dz
		local u = len2 > 0 and math.clamp(((x - a[1]) * dx + (y - a[2]) * dy + (z - a[3]) * dz) / len2, 0, 1) or 0
		local d = (x - a[1] - dx * u) ^ 2 + (y - a[2] - dy * u) ^ 2 + (z - a[3] - dz * u) ^ 2
		if d < best then best, at = d, run + u * math.sqrt(len2) end
		run += math.sqrt(len2)
	end
	return at
end

-- the slice of a box between two heights: its lower edge and its height, or nothing
function R.slab(y: number, h: number, low: number, high: number): (number?, number?)
	local a, b = math.max(y, low), math.min(y + h, high)
	if b - a < 0.05 then return nil, nil end
	return a, b - a
end

-- between which two frames of a movement second t lies, and how far
function R.frameAt(poses: { { number } }, t: number): (number, number, number)
	local n = #poses
	if t <= poses[1][1] then return 1, 1, 0 end
	for i = 2, n do
		if t < poses[i][1] then
			return i - 1, i, (t - poses[i - 1][1]) / math.max(poses[i][1] - poses[i - 1][1], 1e-3)
		end
	end
	return n, n, 0
end

-- one look at somebody in the mountain's breath (studs from the mine's zero): the speed they get, and what they do next.
-- phase: "rise" up the middle, "carry" over the gallery, "set" down on it, "sink" back to where there is ground under them, "done"
function R.lift(b: any, phase: string, x: number, y: number, z: number, spot: { number }, ground: boolean): (string, number, number, number)
	local dx, dz = x - b.axis[1], z - b.axis[2]
	local r = math.sqrt(dx * dx + dz * dz)
	if phase == "sink" then
		if ground then return "done", 0, 0, 0 end
		return phase, 0, -b.down, 0
	end
	local top = b.crown[2] + b.over
	if phase == "rise" then
		if y < top - 0.5 then
			local k = r > b.reach * 0.5 and 1.6 or 0 -- clear of balconies and of the great diamond
			return phase, -dx * k, math.min(b.rise, (top - y) * 3 + 2), -dz * k
		end
		phase = "carry"
	end
	local cx, cz = b.crown[1] - b.axis[1], b.crown[3] - b.axis[2]
	local long = math.sqrt(cx * cx + cz * cz)
	local out = spot[2] / long -- people side by side and behind each other, never on one spot
	local gx, gz = b.crown[1] - cz / long * spot[1] + cx * out - x, b.crown[3] + cx / long * spot[1] + cz * out - z
	local far = math.sqrt(gx * gx + gz * gz)
	if phase == "carry" and far < 1.2 then phase = "set" end
	if phase == "set" then
		if ground then return "done", 0, 0, 0 end
		return phase, gx, -b.down, gz
	end
	local v = math.min(b.carry, far * 3 + 2) / math.max(far, 0.01)
	return phase, gx * v, (top - y) * 2, gz * v
end

-- a stone that stands on a needle (Platinum Cave). pull: what people put on it, each weight times how far out they stand (-1 to 1 along its own x).
-- rest: the angle it lies at alone, in degrees; hold: the pull its own ore withstands; soft: how much more or less pull swings it from level to its end
function R.lean(rest: number, hold: number, soft: number, pull: number): number
	local side = rest < 0 and -1 or 1
	return math.abs(rest) * math.clamp((side * hold - pull) / soft, -1, 1)
end

-- how it stands then: x, y, z and the nine numbers of the turning. s: at, yaw (degrees)
function R.tilt(s: any, lean: number): (number, number, number, number, number, number, number, number, number, number, number, number)
	local cy, sy, cb, sb = math.cos(math.rad(s.yaw)), math.sin(math.rad(s.yaw)), math.cos(math.rad(lean)), math.sin(math.rad(lean))
	return s.at[1], s.at[2], s.at[3], cy * cb, -cy * sb, sy, sb, cb, 0, -sy * cb, sy * sb, cy
end

-- is somebody whose middle is at this point standing on it, and how far out (-1 to 1), else nil. reach: from a player's middle down to the stone
function R.onStone(s: any, lean: number, x: number, y: number, z: number, reach: number): number?
	local cy, sy, cb, sb = math.cos(math.rad(s.yaw)), math.sin(math.rad(s.yaw)), math.cos(math.rad(lean)), math.sin(math.rad(lean))
	local dx, dy, dz = x - s.at[1], y - s.at[2], z - s.at[3]
	local along, above, aside = dx * cy * cb + dy * sb - dz * sy * cb, -dx * cy * sb + dy * cb + dz * sy * sb, dx * sy + dz * cy
	if math.abs(along) > s.half + 1 or math.abs(aside) > s.wide * 1.3 or above < 0.5 or above > reach then return nil end
	return math.clamp(along / s.half, -1, 1)
end

-- a tune of n notes, every note once; roll(a, b) gives a whole number
function R.tune(n: number, roll: (number, number) -> number): { number }
	local out = {}
	for i = 1, n do out[i] = i end
	for i = n, 2, -1 do
		local j = roll(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

return R
