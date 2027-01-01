--!strict
--!native
-- Purpose: what a leviathan does to the sea: swell before her, a hump over her back, wake, trough, boiling water and waves where she breaks through.
-- Dependencies: SeaConfig.Beasts. Pure numbers; Sea puts them into its height, so ships, swimmers and the drawn water get the same.
-- Public: build(record) -> Beast?, at(beast, x, z, t) -> rise, white water, calm (1 = the waves as they are), dark; pull(beast, x, z, t) -> vx, vz; head(beast, t) -> x, y, z, throw(beast, gate, t, sheet, surface) feeds the water she throws into the air; spine(beast, t, behind) -> x, y, z.
--
-- A record is { who, path = { { t, x, z, y, open? }, ... }, feet = { { x, z, t, strength }, ... }? }: the way the middle of her body goes, y above still water
-- (below 0 while she is under it), open 0..1 for a mouth that drinks, and where a walking one has set down her feet. Her body follows her head along that very curve,
-- so one short list tells everybody where all of her is, and at which spots and moments she comes through the surface.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))

local SeaBeast = {}

local sqrt, exp, sin, cos, max, min, abs, clamp, floor = math.sqrt, math.exp, math.sin, math.cos, math.max, math.min, math.abs, math.clamp, math.floor
local TAU = math.pi * 2
local ALL = Config.Beasts
local STEP, SKIP = ALL.Step, 4

type Gate = { x: number, z: number, s: number, t: number, gone: number, out: boolean }
export type Beast = {
	kind: any, n: number, back: { number }, flat: { number }, x: { number }, y: { number }, z: { number }, t: { number }, path: { { number } }, feet: { { number } }, gates: { Gate },
	x0: number, x1: number, z0: number, z1: number, reach: number, from: number, to: number,
	when: number, open: number, head: number, lo: number, hi: number,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Time at which her head is `s` studs along the curve; beyond its end she goes on as fast as before.
local function timeAt(b: Beast, s: number): number
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	return b.t[i] + (b.t[i + 1] - b.t[i]) * (s / STEP - (i - 1))
end

local function headAt(b: Beast, t: number): number
	local lo, hi = 1, b.n - 1
	while lo < hi do
		local m = (lo + hi + 1) // 2
		if b.t[m] <= t then
			lo = m
		else
			hi = m - 1
		end
	end
	return (lo - 1 + (t - b.t[lo]) / (b.t[lo + 1] - b.t[lo])) * STEP
end

-- Half her thickness `u` studs behind her nose.
local function girth(kind: any, u: number): number
	local list = kind.girth
	local p = clamp(u / kind.length, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return kind.thick / 2 * (list[i] + (list[i + 1] - list[i]) * (p - i))
end

-- nil when the record can't be followed: unknown animal, fewer than two places, or times that don't rise.
function SeaBeast.build(record: any): Beast?
	local kind, path = ALL.Kinds[record.who], record.path
	if not kind or type(path) ~= "table" or #path < 2 then
		return nil
	end
	for i = 2, #path do
		if path[i][1] <= path[i - 1][1] then
			return nil
		end
	end
	-- a soft curve through the places, then cut into equal lengths
	local x, y, z, at = {}, {}, {}, {}
	local px, py, pz, pt = path[1][2], path[1][4], path[1][3], path[1][1]
	local left = 0
	local function put(qx: number, qy: number, qz: number, qt: number)
		local far = sqrt((qx - px) ^ 2 + (qy - py) ^ 2 + (qz - pz) ^ 2)
		while far > 0 and left <= far and #x < ALL.Points do
			local k = left / far
			table.insert(x, px + (qx - px) * k)
			table.insert(y, py + (qy - py) * k)
			table.insert(z, pz + (qz - pz) * k)
			table.insert(at, pt + (qt - pt) * k)
			left += STEP
		end
		left -= far
		px, py, pz, pt = qx, qy, qz, qt
	end
	for i = 1, #path - 1 do
		local p, q = path[i], path[i + 1]
		local before, after = path[i - 1] or p, path[i + 2] or q
		local long = q[1] - p[1]
		for j = 1, ALL.Cuts do
			local u = j / ALL.Cuts
			local function mix(c: number): number
				local m0, m1 = (q[c] - before[c]) / (q[1] - before[1]) * long, (after[c] - p[c]) / (after[1] - p[1]) * long
				local u2, u3 = u * u, u * u * u
				return (2 * u3 - 3 * u2 + 1) * p[c] + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * q[c] + (u3 - u2) * m1
			end
			put(mix(2), mix(4), mix(3), p[1] + long * u)
		end
	end
	local n = #x
	local still = n < 2
	if still then -- she stays where she is: one step in a hundred days
		local p = path[1]
		x[1], y[1], z[1], at[1] = p[2], p[4], p[3], p[1]
		x[2], y[2], z[2], at[2] = p[2] + STEP, p[4], p[3], p[1] + 1e7
		n = 2
	end
	local b: Beast = {
		kind = kind, n = n, back = table.create(n, 0), flat = table.create(n, 0), x = x, y = y, z = z, t = at, path = path, feet = record.feet or {}, gates = {}, x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge,
		reach = kind.reach, from = path[1][1], to = path[#path][1] + (if still then 0 else kind.length * (at[n] - at[1]) / ((n - 1) * STEP)) + ALL.After, when = -1, open = 1, head = 0, lo = 1, hi = 1,
	}
	for i = 1, n do
		-- her back stands over her middle where she lies level, and beside it where she rises or falls
		local h, k = max(i - 1, 1), min(i + 1, n)
		local flat = sqrt((x[k] - x[h]) ^ 2 + (z[k] - z[h]) ^ 2)
		b.back[i] = y[i] + kind.thick / 2 * flat / max(sqrt(flat * flat + (y[k] - y[h]) ^ 2), 1e-3)
		b.flat[i] = if i == 1 then 0 else b.flat[i - 1] + sqrt((x[i] - x[h]) ^ 2 + (z[i] - z[h]) ^ 2)
		b.x0, b.x1, b.z0, b.z1 = min(b.x0, x[i]), max(b.x1, x[i]), min(b.z0, z[i]), max(b.z1, z[i])
	end
	for i = 1, n - 1 do
		if (y[i] < 0) ~= (y[i + 1] < 0) then
			local k = y[i] / (y[i] - y[i + 1])
			local s = (i - 1 + k) * STEP
			table.insert(b.gates, {
				x = x[i] + (x[i + 1] - x[i]) * k, z = z[i] + (z[i + 1] - z[i]) * k, s = s, out = y[i] < 0,
				t = timeAt(b, s), gone = timeAt(b, s + kind.length),
			})
		end
	end
	return b
end

-- The middle of her body `behind` studs after her nose.
function SeaBeast.spine(b: Beast, t: number, behind: number): (number, number, number)
	local s = headAt(b, t) - behind
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	local k = s / STEP - (i - 1)
	return b.x[i] + (b.x[i + 1] - b.x[i]) * k, b.y[i] + (b.y[i + 1] - b.y[i]) * k, b.z[i] + (b.z[i + 1] - b.z[i]) * k
end

function SeaBeast.head(b: Beast, t: number): (number, number, number)
	return SeaBeast.spine(b, t, 0)
end

-- Remembers the head's place for the many corners that ask for the same moment.
local function tick(b: Beast, t: number)
	if b.when ~= t then
		b.when, b.head = t, headAt(b, t)
		local path, j = b.path, 1
		while j < #path - 1 and path[j + 1][1] <= t do
			j += 1
		end
		local from, to = path[j][5] or 1, path[j + 1][5] or 1
		b.open = from + (to - from) * smooth((t - path[j][1]) / (path[j + 1][1] - path[j][1])) -- how wide a mouth stands open
		b.lo = clamp(floor((b.head - b.kind.length - b.kind.trail) / STEP) + 1, 1, b.n - 1)
		b.hi = clamp(floor((b.head + b.kind.ahead) / STEP) + 1, b.lo, b.n - 1)
	end
end

-- The nearest spot of her way: how far along it, how far aside, which way it runs there, on which side, and 0..1 how clearly it is the nearest.
local function nearest(b: Beast, x: number, z: number): (number, number, number, number, number, number)
	local X, Z = b.x, b.z
	local best, at = math.huge, b.lo
	for i = b.lo, b.hi, SKIP do
		local d = (x - X[i]) ^ 2 + (z - Z[i]) ^ 2
		if d < best then
			best, at = d, i
		end
	end
	best = math.huge
	local s, dx, dz, ux, uz, along = 0, 0, 0, 1, 0, 0
	for i = max(at - SKIP, b.lo), min(at + SKIP, b.hi) do
		local ax, az = X[i + 1] - X[i], Z[i + 1] - Z[i]
		local long = ax * ax + az * az
		if long > 1e-4 then
			local u = ((x - X[i]) * ax + (z - Z[i]) * az) / long
			-- past both ends of what counts now her way goes straight on
			u = clamp(u, if i == b.lo then -1e3 else 0, if i == b.hi then 1e3 else 1)
			local ox, oz = x - X[i] - ax * u, z - Z[i] - az * u
			local d = ox * ox + oz * oz
			if d < best then
				local m = 1 / sqrt(long)
				best, s, dx, dz, ux, uz = d, (i - 1 + u) * STEP, ox, oz, ax * m, az * m
				along = b.flat[i] + u * long * m
			end
		end
	end
	-- inside a bend several stretches are equally near: there none counts, or the water would tear. Measured against a straight way.
	local d, sure = sqrt(best), 1
	for i = b.lo, if d > 60 then b.hi else b.lo - 1, SKIP do -- right over her there is no doubt
		local away = abs(b.flat[i] - along)
		if away > 150 then
			sure = min(sure, (sqrt((x - X[i]) ^ 2 + (z - Z[i]) ^ 2) - d) / (sqrt(best + away * away) - d))
		end
	end
	return s, d, ux, uz, dx * uz - dz * ux, smooth((sure - 0.08) / 0.4)
end

-- One wave running outward from a spot, `age` seconds old: a crest and the trough behind it.
local RING = ALL.Ring
local function ring(r: number, age: number, high: number, wide: number): (number, number)
	if age <= 0 or age >= RING.Life then
		return 0, 0
	end
	local at = RING.Speed * age
	local s = (r - at) / wide
	if s > 2.6 or s < -4 then
		return 0, 0
	end
	local fall = smooth(age / 1.2) * smooth((1 - age / RING.Life) * 2.5) / (1 + at / RING.Half)
	return high * fall * (exp(-s * s) - 0.5 * exp(-(s + 1.7) ^ 2)), fall * exp(-(s - 0.25) ^ 2 * 5)
end

local FALL = ALL.Fall
-- Falling water where it lands: each cell of the sea is struck again and again, a white burst that opens to a ring and drifts apart. force 0..1 = how much comes down.
local function landing(x: number, z: number, t: number, force: number): number
	if force < 0.02 then
		return 0
	end
	local i, k = floor(x / FALL.Cell), floor(z / FALL.Cell)
	local n = (sin(i * 127.1 + k * 311.7) * 43758.5453) % 1
	local beat = t / (FALL.Every * (0.75 + 0.5 * n)) + n * 7
	local age, blow = beat % 1, floor(beat)
	local m = (sin(i * 269.5 + k * 183.3 + blow * 77.7) * 24634.6345) % 1
	if m > force * 1.6 then
		return 0
	end
	local px, pz = (i + 0.35 + 0.3 * m) * FALL.Cell, (k + 0.35 + 0.3 * ((m * 9.7) % 1)) * FALL.Cell
	local r = sqrt((x - px) ^ 2 + (z - pz) ^ 2) / (FALL.Cell * (0.2 + 0.36 * sqrt(age)))
	local torn = math.noise(x / 13, z / 13, blow * 3.1)
	return smooth((1.05 - r + torn * 0.9) * 1.8) * (1 - 0.75 * smooth((0.75 - r) * 2) * smooth(age * 2)) * smooth(age * 9) * (1 - age * age) * min(0.45 + force, 1)
end

local BOIL = ALL.Boil
-- The spot where her body comes through the surface: it domes up before her, boils round her and sinks in when she is gone.
local function gate(b: Beast, g: Gate, x: number, z: number, t: number): (number, number)
	local age = t - g.t
	if age < -BOIL.Before or t > g.gone + RING.Life then
		return 0, 0
	end
	local kind = b.kind
	local R = max(girth(kind, b.head - g.s), kind.thick * 0.15) -- what of her is in the hole now
	local r = sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2)
	local high = if g.out then kind.breach else kind.plunge
	local y, foam = ring(r, age, high, kind.wave)
	local y2, f2 = ring(r, t - g.gone, high * BOIL.Last, kind.wave * 0.8) -- the hole she leaves closes with a blow
	y, foam = y + y2, max(foam, f2)
	local q = r / R
	if g.out and r < kind.thick * 3 and t < g.gone + 5 then
		-- the sea swells into a dome over what comes, white veins open on its top, then it hangs round her like a collar
		local lift = smooth(1 + age / BOIL.Before) ^ 2 * (1 - 0.65 * smooth(age / 3)) * (1 - smooth((t - g.gone) / 5))
		y += kind.thick * BOIL.Dome * lift * exp(-(r / (kind.thick * 0.85)) ^ 2)
		if age > -2.4 and age < 3 then
			local open = smooth((age + 2.4) / 2) * (1 - smooth(age / 3))
			local vein = 1 - abs(math.noise(x / 70, z / 70, g.s)) * 5 + math.noise(x / 24, z / 24, t * 0.7)
			foam = max(foam, smooth((vein - 1.3 + 2.1 * open * exp(-(r / (kind.thick * 0.75)) ^ 2)) / 0.5) * smooth(open * 3))
		end
	end
	if q < 7 then
		local left = 1 - smooth((t - g.gone) / BOIL.Rest)
		if not g.out then
			-- she drags the sea down after her, a rim round the hole
			local drag = smooth(age / 3) * (1 - smooth((t - g.gone - 3) / 7))
			y -= R * BOIL.Hole * drag * (exp(-(q / 1.6) ^ 2) - 0.45 * exp(-(q - 2.7) ^ 2))
		end
		-- torn white water: a closed belt at her skin, streets and patches farther out
		local hole = math.noise(x / 46, z / 46, t * 0.35 + g.s) + 0.5 * math.noise(x / 19, z / 19, t * 0.6)
		local wide = BOIL.White * (0.55 + 0.45 * smooth(age / 9))
		local belt = smooth(age / 0.8 + 1) * left * (1 - smooth((q - 1.1) / wide))
		foam = max(foam, smooth((hole + 1.5 * belt - 0.42) / 0.35) * smooth(belt * 4))
		y += BOIL.Heave * hole * belt -- it seethes
	end
	-- the first white belt lets go of her and runs out after the wave, drawn into threads and thinner on its way
	if age > 0 and age < BOIL.Run then
		local out = R * 0.9 + BOIL.Speed * age
		local band = exp(-((r - out) / (R * 0.5 + 9 * age)) ^ 2) * (1 - smooth(age / BOIL.Run))
		if band > 0.02 then
			local n = max(r, 1)
			local torn = math.noise((x - g.x) / n * 7, (z - g.z) / n * 7, (r - out) / 90 + g.s) + 0.6 * math.noise(x / 21, z / 21, t * 0.3)
			foam = max(foam, smooth((torn + 1.5 * band - 0.5) / 0.4))
		end
	end
	return y, foam
end

local THROW = ALL.Throw
-- The water she throws up where she breaks through or goes in. sheet: the ships' ThrownSheet, two strips, each a closed ring of points; call it before every step of the sheet.
-- The inner ring is thrown high, the outer one low and wide; while the rest of her follows, both go on boiling. False once nothing more is thrown.
function SeaBeast.throw(b: Beast, g: Gate, t: number, sheet: any, surface: (number, number) -> number): boolean
	local age, n = t - g.t + THROW.Early, sheet.points
	local R = max(girth(b.kind, b.head - g.s), b.kind.thick * 0.2)
	local blow = smooth(age / 0.9) * (1 - smooth((age - THROW.Early - 0.6) / THROW.Lasts))
	local boil = THROW.Boil * smooth((age - THROW.Early) / 2) * (1 - smooth((t - g.gone + 1) / 2))
	local live = age > 0 and t < g.gone + 1
	for q = 1, 2 do
		local up = if q == 1 then THROW.Up else THROW.Up * THROW.Low
		local out = if g.out then THROW.Out[q] else THROW.Out[q] * 1.35
		local far = R * (if q == 1 then 1.05 else 1.6) + 6
		for i = 1, n do
			local a = (i - 1) % (n - 1) / (n - 1) * TAU -- the last point is the first
			local c, e = cos(a), sin(a)
			local tongue = 0.95 + 1.1 * math.noise(c * 1.5 + g.s, e * 1.5, t * 0.35 + q * 5) + 0.22 * math.noise(c * 4, e * 4 + g.s, t * 0.9)
			local force = if live then clamp(tongue, 0.25, 1.4) * (up * blow + boil * max(0, 0.6 + 2.2 * math.noise(c * 3, e * 3, t * 0.8 + q))) else 0
			local x, z = g.x + c * far, g.z + e * far
			local side = out * (0.35 + 0.65 * blow) * (0.8 + 0.4 * tongue)
			sheet:launch(q, i, x, surface(x, z), z, c * side, force, e * side, force)
		end
	end
	return live
end

function SeaBeast.at(b: Beast, x: number, z: number, t: number): (number, number, number, number)
	if t < b.from or t > b.to or x < b.x0 - b.reach or x > b.x1 + b.reach or z < b.z0 - b.reach or z > b.z1 + b.reach then
		return 0, 0, 1, 0
	end
	tick(b, t)
	local kind = b.kind
	local s, d, _, _, side, sure = nearest(b, x, z)
	local u = b.head - s -- studs behind her nose, below 0 before her
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	local back = b.back[i] + (b.back[i + 1] - b.back[i]) * clamp(s / STEP - (i - 1), 0, 1)
	local deep = max(-back, 0)
	local near = 1 - smooth((deep - kind.shows[1]) / (kind.shows[2] - kind.shows[1])) -- 1 = just below the surface or through it, 0 = too deep to be noticed
	local begun = smooth((t - b.from) / 4) * smooth((b.to - t) / 6)
	local y, foam, calm, dark = 0, 0, 1, 0
	near *= begun * sure
	if near > 0 then
		local R = girth(kind, u)
		local w = R * 1.15 + deep * 0.8 -- the deeper, the broader and flatter
		local over = exp(-(d / w) ^ 2)
		local body = smooth(u / (kind.thick * 1.7) + 0.3) * -- it grows in slowly: her head lifts a stern before the bow, and throws nobody
			 (1 - smooth((u - kind.length * 0.55) / (kind.length * 0.45)))
		local through = 1 - 0.75 * smooth(back / R) -- once she is out of the water the hump runs off her
		if kind.hump then
			local h = kind.hump
			local beat = 0.62 + 0.38 * cos(TAU * (u / h.long + t * h.pace))
			y += h.high * near * body * through * beat * (over - 0.38 * exp(-((d - 2.1 * w) / w) ^ 2))
		end
		-- long low swell that runs before her, whatever the wind does
		if u < R and kind.swell then
			local p = kind.swell
			local v = max(R - u, 0)
			local fade = smooth(v / (p.long * 0.4)) * (1 - smooth(v / kind.ahead))
			y += p.high * near * fade * exp(-(d / (w * 1.9 + v * 0.35)) ^ 2) * cos(TAU * v / p.long)
		end
		-- behind her the sea sinks after her
		local gap = u - kind.length * 0.8
		if gap > 0 then
			y -= kind.suck * near * smooth(gap / (kind.length * 0.15)) * (1 - smooth((gap - kind.length * 0.2) / kind.trail)) * exp(-(d / (w * 1.2)) ^ 2)
		end
		-- two arms of white water that open from her head
		if u > 0 and kind.arms then
			local a = kind.arms
			local thin = smooth(u / a.long)
			local arm = w * 1.1 + u * a.open + a.wide * 1.1 * math.noise(s / 210, side * 0.002, 9.3)
			local wide = a.wide * (1 - 0.6 * thin) + u * 0.02
			local k = near * (1 - thin) * smooth(u / R) * exp(-((d - arm) / wide) ^ 2)
			y += a.high * k
			-- long threads that lie the way she swims, torn off one from another
			local torn = math.noise(s / 230, side / 15, 2.7) + 0.7 * math.noise(s / 95, side / 9, 7.1) + 0.35 * math.noise(x / 24, z / 24, 4.4)
			foam = max(foam, smooth((torn * 1.25 + 1.55 * k * a.white - 0.62 - 0.25 * thin) / 0.45) * smooth(k * 5))
		end
		-- over her back the small waves die: the sea lies smooth and dark as oil
		local quiet = near * smooth(u / (kind.thick * 1.7) + 0.7) * (1 - smooth((u - kind.length) / (kind.trail * 0.5))) * (1 - smooth((d - w * 1.1) / (w * 0.9)))
		calm = 1 - kind.calm * quiet
		dark = quiet * through
		-- where her back lies bare the sea breaks along both its sides
		if back > 0 and u > 0 and u < kind.length then
			local torn = math.noise(x / 34, z / 34, t * 0.5) + 0.5 * math.noise(x / 14, z / 14, t * 0.8)
			foam = max(foam, body * smooth(back / 25) * smooth((torn + 1.7 * (1 - smooth(abs(d - R) / (R * 0.55))) - 0.8) / 0.35))
		end
		-- what runs off her strikes the sea under her
		if back > R and u > 0 then
			for _, g in b.gates do
				local gone = b.head - g.s
				if g.out and gone > u then
					local wet = exp(-(t - g.t) * (1 - u / gone) / FALL.Dry) * smooth((back - R) / 60) * (1 - smooth((back - R) / FALL.High))
					foam = max(foam, landing(x, z, t, wet * (1 - smooth((d - R * 0.8) / (R * 1.1)))) * smooth(near * 2))
				end
			end
		end
		if kind.hush then -- she listens, and the sea holds its breath in a wide circle round her head
			local r = sqrt(d * d + u * u)
			calm = min(calm, 1 - kind.hush.share * begun * (1 - smooth((r - kind.hush.radius * 0.6) / (kind.hush.radius * 0.4))))
		end
		local bowl = kind.bowl
		if bowl then -- the sea sinks in a circle over her, and breathes or turns
			local hx, _, hz = SeaBeast.spine(b, t, 0)
			local r = sqrt((x - hx) ^ 2 + (z - hz) ^ 2) / bowl.radius
			if r < 1.8 then
				local breath = 1 - bowl.breath * (0.5 + 0.5 * cos(TAU * (t - b.from) / bowl.every))
				y -= bowl.sink * near * breath * b.open * (1 - smooth((r - bowl.flat) / (1 - bowl.flat)) - 0.3 * exp(-((r - 1.15) / 0.16) ^ 2))
				calm = min(calm, 1 - near * 0.8 * (1 - smooth((r - 0.6) / 0.5)))
				dark = max(dark, near * (1 - smooth((r - 0.55) / 0.45)))
				local turn = math.atan2(z - hz, x - hx)
				local line = if bowl.arms > 0
					then smooth((sin(turn * bowl.arms + r * 7 - t * bowl.turn) + 0.5 * math.noise(x / 60, z / 60, 3.1) - 0.55) / 0.4) * smooth(r * 4) -- threads that wind inward
					else smooth((1 - abs(r - 1.02 - 0.07 * abs(sin(turn * 5.5))) / 0.07) + 0.6 * math.noise(x / 40, z / 40, 1.2)) -- a torn rim with points like teeth
				foam = max(foam, near * line * (1 - smooth((r - 1.05) / 0.25)) * 0.85)
			end
		end
	end
	for _, f in b.feet do -- one heavy ring for every foot that comes down
		local ry, rf = ring(sqrt((x - f[1]) ^ 2 + (z - f[2]) ^ 2), t - f[3], kind.step * f[4], kind.wave * 0.7)
		y += ry
		foam = max(foam, rf * 0.55)
	end
	for _, g in b.gates do
		local gy, gf = gate(b, g, x, z, t)
		y += gy
		foam = max(foam, gf)
	end
	return y, min(foam, 1), calm, dark
end

-- How she drags the water: along with her body, into the hole where she dives, round and inward over a bowl.
function SeaBeast.pull(b: Beast, x: number, z: number, t: number): (number, number)
	if t < b.from or t > b.to or x < b.x0 - b.reach or x > b.x1 + b.reach or z < b.z0 - b.reach or z > b.z1 + b.reach then
		return 0, 0
	end
	tick(b, t)
	local kind = b.kind
	local vx, vz = 0, 0
	local s, d, ux, uz, _, sure = nearest(b, x, z)
	local u = b.head - s
	local back = b.back[clamp(floor(s / STEP) + 1, 1, b.n)]
	local near = (1 - smooth((max(-back, 0) - kind.shows[1]) / (kind.shows[2] - kind.shows[1]))) * smooth((t - b.from) / 4) * sure
	local w = kind.thick * 0.9
	local along = kind.drag * near * exp(-(d / w) ^ 2) * smooth(u / w) * (1 - smooth((u - kind.length) / kind.trail))
	vx, vz = ux * along, uz * along
	for _, g in b.gates do
		if not g.out and t > g.t then
			local dx, dz = g.x - x, g.z - z
			local r = max(sqrt(dx * dx + dz * dz), 1)
			local k = kind.drag * 1.5 * smooth((t - g.t) / 3) * (1 - smooth((t - g.gone - 3) / 7)) * exp(-(r / (kind.thick * 2.4)) ^ 2) * min(r / kind.thick, 1)
			vx += dx / r * k
			vz += dz / r * k
		end
	end
	local bowl = kind.bowl
	if bowl then
		local hx, _, hz = SeaBeast.spine(b, t, 0)
		local dx, dz = hx - x, hz - z
		local r = max(sqrt(dx * dx + dz * dz), 1)
		local q = r / bowl.radius
		if q < 1.8 then
			local k = near * min(q * 2, 1) * (1 - smooth((q - 0.8) / 1))
			vx += (dx * bowl.draw + dz * bowl.round) / r * k
			vz += (dz * bowl.draw - dx * bowl.round) / r * k
		end
	end
	return vx, vz
end

return SeaBeast
