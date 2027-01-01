--!strict
-- Purpose: her blessing as pure motion: where every coil, eye, the swimmer and the light are at second t of the scene (0 to 14). Nothing here touches the game.
-- Dependencies: none. Same numbers as the film (project file leviathans/round-3, scene `blessing`); offline-tests/goddess_test.py holds both against each other.
-- Public: Seconds, Tilt; coils(t) -> { { mesh, near (no farther off than she is), places, aims, ups } }, eyes(t) -> { { near, at, back, size, yaw, pitch, open } }, head(t), swimmer(t), light(t) -> at, strength.
--   Space of the scene: the eye of the viewer at 0,0,0 looking along +z with y up, so the right of the picture is -x.

local Stage = { Seconds = 14, Tilt = 50 }
type V = vector
local vec, dot, cross = vector.create, vector.dot, vector.cross
local unit, long = vector.normalize, vector.magnitude

local TY = math.tan(math.rad(Stage.Tilt / 2))
local TX = TY * 16 / 9
local JOINTS = 24 -- bones of one coil
local THICK = 1.35 -- how much bigger than its model a coil is laid
local LENGTH = 1960 * THICK
local RADIUS = { L = 98 * THICK, M = 78 * THICK, S = 58 * THICK } -- the three thicknesses there are models of
local REACH = 33 -- how far an eye of size 1 pushes the coils apart

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
-- a value that rests at each key and eases between them: { second, value, second, value, ... }
local function key(t: number, k: { number }): number
	if t <= k[1] then
		return k[2]
	end
	for i = 3, #k, 2 do
		if t < k[i] then
			return lerp(k[i - 1], k[i + 1], smooth((t - k[i - 2]) / (k[i] - k[i - 2])))
		end
	end
	return k[#k]
end
Stage.key = key

-- a place in the picture: right and up from -1 to 1, and how far off
local function at(right: number, up: number, far: number): V
	return vec(-right * far * TX, up * far * TY, far)
end

---------------------------------------------------------------------- paths

type Path = { p: { V }, s: { number }, long: number }

-- lengths along a row of points
local function measure(p: { V }): Path
	local s = table.create(#p, 0)
	for i = 2, #p do
		s[i] = s[i - 1] + long(p[i] - p[i - 1])
	end
	return { p = p, s = s, long = s[#p] }
end

-- a soft curve through a few points (centripetal, as in the film), cut into short pieces
local function curve(list: { V }): Path
	local out = { list[1] }
	for i = 1, #list - 1 do
		local b, c = list[i], list[i + 1]
		local a, d = list[i - 1] or (b * 2 - c), list[i + 2] or (c * 2 - b)
		local ab, bc, cd = math.sqrt(math.max(long(b - a), 1e-4)), math.sqrt(long(c - b)), math.sqrt(math.max(long(d - c), 1e-4))
		local m1 = ((b - a) / ab - (c - a) / (ab + bc) + (c - b) / bc) * bc
		local m2 = ((c - b) / bc - (d - b) / (bc + cd) + (d - c) / cd) * bc
		for k = 1, 40 do
			local u = k / 40
			local u2, u3 = u * u, u * u * u
			table.insert(out, b * (2 * u3 - 3 * u2 + 1) + m1 * (u3 - 2 * u2 + u) + c * (3 * u2 - 2 * u3) + m2 * (u3 - u2))
		end
	end
	return measure(out)
end

-- the point `s` studs along; past the ends it goes straight on. `from` = where the last search ended, so a walk along the path is cheap.
local function along(path: Path, s: number, from: number?): (V, number)
	local p, l = path.p, path.s
	local n = #p
	if s <= 0 then
		return p[1] + unit(p[2] - p[1]) * s, 1
	elseif s >= path.long then
		return p[n] + unit(p[n] - p[n - 1]) * (s - path.long), n - 1
	end
	local i = from or 1
	while l[i + 1] < s do
		i += 1
	end
	return p[i] + (p[i + 1] - p[i]) * ((s - l[i]) / (l[i + 1] - l[i])), i
end

---------------------------------------------------------------------- her body

-- Two coils lie against each other along `line`; where they part, an eye looks out: the coils are its lids. eyes: right, up, size, second it opens, second it blinks.
type Pair = { upper: string, lower: string, side: boolean?, near: boolean?, line: { V }, eyes: { { number } } }
local SEAMS: { Pair } = {
	{ upper = "L", lower = "L", line = { at(-1.75, 0.48, 1080), at(-1.22, 0.5, 1010), at(-0.72, 0.34, 1000), at(-0.4, -0.1, 1040), at(0, -0.62, 1100) }, eyes = { { -0.8, 0.4, 2.2, 4.3, 7.9 }, { -0.46, -0.02, 1.2, 6.3, 8.6 } } },
	{ upper = "M", lower = "S", line = { at(-1.6, 1.12, 1560), at(-1.05, 0.78, 1500), at(-0.52, 0.86, 1480), at(-0.05, 1.25, 1500) }, eyes = { { -0.8, 0.8, 1.7, 5, 8.2 }, { -0.22, 1, 1.1, 7, 9 } } },
	{ upper = "M", lower = "M", side = true, line = { at(1.3, 1.7, 980), at(1, 0.95, 960), at(0.8, 0.2, 950), at(0.86, -0.45, 960), at(1.1, -1.2, 980) }, eyes = { { 0.8, 0.16, 1.9, 4.9, 9.9 }, { 0.86, -0.46, 1.1, 6.7, 8.4 } } },
	{ upper = "L", lower = "M", near = true, line = { at(-1.7, -0.85, 820), at(-0.95, -0.62, 790), at(-0.25, -0.98, 780), at(0.5, -0.84, 780), at(1.15, -1.12, 800) }, eyes = { { -0.88, -0.62, 1.9, 5.6, 8.8 }, { 0.52, -0.84, 1.35, 5.2, 7.7 } } },
	{ upper = "S", lower = "S", line = { at(-0.05, 1.35, 1680), at(0.42, 0.8, 1640), at(0.98, 0.74, 1620), at(1.7, 0.46, 1650) }, eyes = { { 0.44, 0.79, 1.4, 5.9, 9.3 }, { 0.88, 0.74, 1.9, 6.1, 8.1 } } },
	{ upper = "S", lower = "S", line = { at(-1.5, -0.42, 2000), at(-0.55, -0.16, 1980), at(0.1, 0.1, 1960), at(0.68, 0.16, 1940), at(1.5, -0.16, 1960) }, eyes = { { 0.6, 0.15, 1.3, 6.5, 8.5 }, { -0.72, -0.2, 1.3, 7.2, 9.2 } } },
}
-- Single coils cross in front of them and behind: roll, studs it slides and from which second.
type Single = { mesh: string, near: boolean?, roll: number, slide: number, from: number, line: { V } }
local SINGLES: { Single } = {
	{ mesh = "M", near = true, roll = 2.2, slide = 90, from = 1, line = { at(-1.35, 1.5, 720), at(-1.13, 0.95, 700), at(-1.26, 0.35, 690), at(-1.75, -0.05, 680) } },
	{ mesh = "S", near = true, roll = -1.8, slide = -80, from = 2, line = { at(1.75, -0.22, 690), at(1.22, -0.62, 680), at(0.98, -1.02, 680), at(1.05, -1.6, 700) } },
	{ mesh = "L", roll = 1.7, slide = -110, from = 2.2, line = { at(1.75, 1.25, 1290), at(1.02, 0.62, 1260), at(0.58, 0.02, 1260), at(0.4, -0.45, 1270), at(0.75, -0.95, 1280), at(1.2, -1.5, 1290) } },
	{ mesh = "L", roll = 2, slide = 80, from = 0.6, line = { at(-0.8, -1.5, 1270), at(-0.42, -0.62, 1260), at(-0.6, 0.1, 1255), at(-0.98, 0.6, 1260), at(-1.15, 1.5, 1280) } },
	{ mesh = "L", roll = 1.6, slide = 100, from = 1.6, line = { at(-1.8, 0.55, 2350), at(-0.6, 0.4, 2300), at(0.22, 0.62, 2300), at(1.1, 0.22, 2300), at(1.8, 0.55, 2350) } },
	{ mesh = "M", roll = -2, slide = -90, from = 2.7, line = { at(-0.25, -1.5, 1720), at(0.02, -0.62, 1690), at(0.58, -0.32, 1680), at(1.22, -0.52, 1690), at(1.8, -0.3, 1700) } },
	{ mesh = "S", roll = 1.9, slide = -60, from = 3.6, line = { at(-1.8, -0.15, 1380), at(-1.15, -0.38, 1300), at(-0.72, -0.95, 1290), at(-0.3, -1.5, 1300) } },
	{ mesh = "S", roll = 2.1, slide = 60, from = 2, line = { at(-0.62, 1.6, 1950), at(-0.22, 0.72, 1950), at(0.12, 0.3, 2140), at(0.7, -0.1, 2180), at(1.05, -0.75, 2100), at(1.2, -1.5, 2000) } },
}
local LID = 1.45 -- roll of a coil that is a lid: its pale edge lies along the seam
local STEPS = 44

type Eye = { s0: number, size: number, wide: number, opens: number, blinks: number, n: number }
type Seam = { path: Path, s: { number }, c: { V }, n: { V }, eyes: { Eye }, sway: number, roll: number, turns: { number } }

local function framed(path: Path, s: number, side: boolean?): (V, V, V)
	local c = along(path, s)
	local d = unit(along(path, s + 6) - along(path, s - 6))
	local v = unit(c)
	local n = unit(cross(d, v))
	if side and n.x > 0 or not side and n.y < 0 then
		n = -n
	end
	return c, n, v
end

local seams: { Seam } = {}
for i, def in SEAMS do
	local path = curve(def.line)
	local seam: Seam = { path = path, s = {}, c = {}, n = {}, eyes = {}, turns = {}, sway = (i - 1) * 1.7, roll = LID + 0.12 * math.sin((i - 1) * 2.3) }
	for k = 0, STEPS do
		local s = path.long * (k / STEPS * 1.2 - 0.1)
		seam.s[k + 1] = s
		seam.c[k + 1], seam.n[k + 1] = framed(path, s, def.side)
	end
	for k, e in def.eyes do
		local best, s0 = math.huge, 0
		for j = 0, 200 do
			local c = along(path, path.long * j / 200)
			local off = (-c.x / c.z / TX - e[1]) ^ 2 + ((c.y / c.z / TY - e[2]) * 0.56) ^ 2
			if off < best then
				best, s0 = off, path.long * j / 200
			end
		end
		table.insert(seam.eyes, { s0 = s0, size = e[3], wide = math.max(80, 0.9 * math.sqrt(2 * e[3] * 42 * math.max(RADIUS[def.upper], RADIUS[def.lower]))), opens = e[4], blinks = e[5], n = (i - 1) * 2 + k - 1 })
	end
	table.insert(seams, seam)
end
local singles = {}
for i, def in SINGLES do
	singles[i] = curve(def.line)
end

-- The eye pushes its lids apart, slowly, stops half way, then all the way. Now and then they press shut for a moment.
local function opened(e: Eye, t: number): number
	local to, shut = e.opens, e.n % 3 == 0 and 1 or 0.12
	return key(t, { to - 0.5, 0, to + 0.5, 0.55, to + 0.9, 0.48, to + 1.7, 1, e.blinks, 1, e.blinks + 0.13, shut, e.blinks + 0.42, 1, 11.4 + e.n * 0.12, 1, 12.2 + e.n * 0.12, 0 })
end
-- An opening is as long as its lids need: bent tighter than a coil is thick, the skin would fold over itself.
local function gap(seam: Seam, s: number, open: { number }): number
	local g = -4
	for i, e in seam.eyes do
		if open[i] > 0 then
			g += open[i] * e.size * REACH * math.exp(-((s - e.s0) / e.wide) ^ 2)
		end
	end
	return g
end
local function wave(seam: Seam, s: number, t: number): number
	return 13 * math.sin(t * 0.6 - s * 0.0045 + seam.sway)
end

export type Coil = { mesh: string, near: boolean, places: { V }, aims: { V }, ups: { V } }

-- lays the bones along the path; every bone looks along it, and none is twisted against the one before
local function lay(mesh: string, near: boolean?, roll: number, place: (number) -> V): Coil
	local places: { V }, aims: { V }, ups: { V } = {}, {}, {}
	for i = 1, JOINTS do
		places[i] = place(((i - 1) / (JOINTS - 1) - 0.5) * LENGTH)
	end
	local u = vec(0, 1, 0)
	local c, s = math.cos(roll), math.sin(roll)
	for i = 1, JOINTS do
		local a = unit(places[math.min(i + 1, JOINTS)] - places[math.max(i - 1, 1)])
		u = unit(u - a * dot(u, a))
		aims[i] = a
		ups[i] = u * c - cross(u, a) * s
	end
	return { mesh = mesh, near = near == true, places = places, aims = aims, ups = ups }
end

function Stage.coils(t: number): { Coil }
	local list = {}
	for i, def in SINGLES do
		local path, slid, from = singles[i], key(t, { def.from, 0, def.from + 4.4, 1, def.from + 5.4, 0.97 }) * def.slide, 1
		table.insert(list, lay(def.mesh, def.near, def.roll, function(s)
			local p
			p, from = along(path, path.long * 0.5 + s + slid, from)
			return p + vec(0, 16 * math.sin(t * 0.55 - s * 0.004 + def.roll), 0)
		end))
	end
	for i, seam in seams do
		local def, open = SEAMS[i], {}
		for k, e in seam.eyes do
			open[k] = opened(e, t)
		end
		for lid = 1, 2 do
			local mesh, sign, wide = lid == 1 and def.upper or def.lower, lid == 1 and 1 or -1, lid == 1 and 1.28 or 0.72
			local r, pts: { V }, before = RADIUS[mesh] * 0.93, {}, 0
			for k = 1, STEPS + 1 do
				local s = seam.s[k]
				pts[k] = seam.c[k] + seam.n[k] * (wave(seam, s, t) + sign * (r + gap(seam, s, open) * wide))
				if k > 1 and s <= seam.eyes[1].s0 then
					before += long(pts[k] - pts[k - 1])
				end
			end
			-- one bone of the coil always lies right beside the first eye, so the lid bends where it should
			local path, step, from = measure(pts), LENGTH / (JOINTS - 1), 1
			local shift = before - path.long * 0.5 + step * 0.5
			seam.turns[lid] = seam.turns[lid] or math.floor(shift / step) -- counted once: counted anew, the skin would leap by a whole bone
			shift -= seam.turns[lid] * step
			table.insert(list, lay(mesh, def.near, sign * seam.roll, function(s)
				local p
				p, from = along(path, path.long * 0.5 + s + shift, from)
				return p
			end))
		end
	end
	return list
end

local LOOKED = at(0.4, -0.4, 430) -- where her eyes meet: a little before the swimmer

export type Look = { near: boolean, at: V, back: V, size: number, yaw: number, pitch: number, open: number }

-- The eyeballs lie behind the seams, the largest deeper, or its back would push through a lid. They open looking past the swimmer, wait, and find them a moment late, a little too far first.
function Stage.eyes(t: number): { Look }
	local list = {}
	for i, seam in seams do
		local def, open = SEAMS[i], {}
		for k, e in seam.eyes do
			open[k] = opened(e, t)
		end
		local thin = math.min(RADIUS[def.upper], RADIUS[def.lower])
		for k, e in seam.eyes do
			local c, n, v = framed(seam.path, e.s0, def.side)
			local size = e.size * 2.15
			local p = c + n * (wave(seam, e.s0, t) + gap(seam, e.s0, open) * 0.28) + v * (size * 30 + thin + math.max(0, e.size - 1.9) * 180)
			local back = -v
			local right = unit(cross(vec(0, 1, 0), back))
			local up = cross(back, right)
			local f = unit(LOOKED - p)
			local found = e.opens + 1.35 + (e.n * 0.61) % 1.1
			local k2 = key(t, { found, 0, found + 0.22, 1.12, found + 0.5, 1 })
			local past = (e.n % 2 == 1 and -1 or 1) * 0.42 + 0.05 * math.sin(t * 0.9 + e.n)
			table.insert(list, {
				near = def.near == true, at = p, back = back, size = size, open = open[k],
				yaw = math.clamp(lerp(past, math.atan2(dot(f, right), dot(f, back)), k2), -0.62, 0.62),
				pitch = math.clamp(lerp((e.n % 3 - 1) * 0.22, -math.asin(math.clamp(dot(f, up), -1, 1)), k2), -0.45, 0.45),
			})
		end
	end
	return list
end

function Stage.swimmer(t: number): (V, number, number)
	return at(0.4, -0.4, 96) + vec(0, key(t, { 0, -3, 4, 0, 9, 1.2 }), 0), key(t, { 0, 0.7, 5, 0.25 }), key(t, { 0, -1.15, 5.4, -0.62, 8, -0.7 })
end

-- the light she gives: it leaves her mouth and comes down to the swimmer
function Stage.light(t: number, mouth: V): (V, number)
	local to = Stage.swimmer(t)
	return mouth + (to - mouth) * key(t, { 5.6, 0.12, 9.2, 0.9 }), key(t, { 5.4, 0, 7.8, 1 })
end

return Stage
