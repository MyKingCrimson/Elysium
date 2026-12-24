--!strict
-- Elysium: Ringbearers — paints the sky bodies' images (suns, moon, stars) into pixel buffers, a few rows at a time.
-- Dependencies: none (pure Luau: math, buffer). SkySystem turns the buffers into EditableImages.
-- API: SkyPainter.job(kind, size, opts) -> Job; SkyPainter.step(job, deadline) -> done; SkyPainter.KINDS.
--
-- Every picture is n x n RGBA8, centred, radius 1 at the image edge. Shapes that are
-- tinted in game (bloom, rays, crown, wine limb) are painted white with their
-- shape in alpha, so ImageColor3 carries the colour from Theme.Sky. The faces and the
-- moon carry their own colours. Painting is split into rows so a frame never pays for
-- a whole picture (SkySystem gives the painter a time budget per frame).

local SkyPainter = {}

export type Job = {
	kind: string,
	size: number,
	buffer: buffer,
	row: number,
	pixel: (x: number, y: number, r: number) -> (number, number, number, number),
}

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Fractal noise from math.noise, about -0.5..0.5 like the preview painter's.
local function fbm(x: number, y: number, seed: number, octaves: number): number
	local total, amp, norm, f = 0, 1, 0, 1
	for k = 0, octaves - 1 do
		total += math.noise(x * f + seed * 17.13, y * f - seed * 9.71, k * 3.3 + seed * 0.37) * amp
		norm += amp
		amp *= 0.5
		f *= 2
	end
	return total / norm * 0.7
end

-- Small seeded random numbers (the same picture on every client).
local function randoms(seed: number, count: number): { number }
	local out = table.create(count)
	local s = (seed * 1103515245 + 12345) % 2147483648
	for i = 1, count do
		s = (s * 1103515245 + 12345) % 2147483648
		out[i] = s / 2147483648
	end
	return out
end

local function angleGap(a: number, b: number): number
	return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
end

type Pixel = (x: number, y: number, r: number) -> (number, number, number, number)
type Opts = { [string]: any }

local KINDS: { [string]: (opts: Opts) -> Pixel } = {}

-- Soft radial light, no edge anywhere.
KINDS.bloom = function(opts)
	local power = opts.Power or 1.8
	return function(_, _, r)
		return 1, 1, 1, math.clamp(1 - r, 0, 1) ^ power
	end
end

-- Moonlight in thin air: a wide soft light and one very faint broad ring in it (`Ring` = where, `Wide` = how broad, shares of the picture).
KINDS.corona = function(opts)
	local ring, wide, share = opts.Ring or 0.62, opts.Wide or 0.12, opts.Share or 0.3
	return function(_, _, r)
		if r >= 1 then return 1, 1, 1, 0 end
		local off = (r - ring) / wide
		return 1, 1, 1, ((1 - r) ^ 2.4 + share * math.exp(-off * off)) * (1 - smooth(0.8, 1, r))
	end
end

-- Broad soft shafts (not lens spikes), already soft at their sides and ends.
KINDS.rays = function(opts)
	local count = opts.Count or 10
	local rnd = randoms(opts.Seed or 5, count * 3)
	local shafts = table.create(count)
	for i = 1, count do
		shafts[i] = {
			at = (i - 1) / count * 2 * math.pi + (rnd[i * 3 - 2] - 0.5) * 0.3,
			width = (0.065 + rnd[i * 3 - 1] * 0.08) * (opts.Wide or 1.7), -- wider than the preview's: it blurred them after
			strength = 0.5 + rnd[i * 3] * 0.5,
		}
	end
	return function(x, y, r)
		if r >= 1 or r < 0.2 then return 1, 1, 1, 0 end
		local ang = math.atan2(y, x)
		local a = 0
		for _, s in shafts do
			local d = angleGap(ang, s.at) / s.width
			if d < 3 then a = math.max(a, math.exp(-d * d) * s.strength) end
		end
		return 1, 1, 1, a * smooth(0.2, 0.5, r) * (1 - smooth(0.3, 1, r))
	end
end

-- What stands off a sun's rim: a thin burning skin, uneven streamers thinning outwards and a
-- few arches of fire. The disc's edge lies at radius `Disc`; `Wild` 0 is an even glow, 1 full
-- streamers. White, tinted in game.
KINDS.crown = function(opts)
	local seed, disc = opts.Seed or 11, opts.Disc or 0.5
	local count, wild = opts.Arches or 3, opts.Wild or 1
	local skin = opts.Skin or 0.45 -- how bright the thin line on the rim is
	local rnd = randoms(seed, math.max(1, count) * 4)
	local arches = table.create(count)
	for i = 1, count do
		local at = rnd[i * 4 - 3] * 2 * math.pi
		arches[i] = {
			x = math.cos(at) * disc * 0.99, y = math.sin(at) * disc * 0.99, -- where it stands on the rim
			c = math.cos(at), s = math.sin(at),
			half = disc * (0.07 + rnd[i * 4 - 2] * 0.08), -- half its width along the rim
			tall = disc * (0.07 + rnd[i * 4 - 1] * 0.09),
			lean = (rnd[i * 4] - 0.5) * 0.8,
		}
	end
	local reach = 1 - disc
	return function(x, y, r)
		if r >= 1 or r < disc * 0.86 then return 1, 1, 1, 0 end
		local ux, uy = x / r, y / r
		local out = math.max(0, r - disc) / disc -- height over the rim, in disc radii
		-- streamers: noise on the circle, drawn out along the radius and bent a little
		local bend = math.noise(ux * 1.7, uy * 1.7, seed + out * 1.2) * 0.35
		local sx, sy = ux - uy * bend, uy + ux * bend
		local broad = math.noise(sx * 2.3, sy * 2.3, seed * 0.7 + out * 0.5) + 0.5
		local thin = math.noise(sx * 9, sy * 9, seed * 1.3 + out * 1.6) + 0.5
		thin = 0.5 + (thin - 0.5) * wild
		local length = 0.05 + (0.20 * math.clamp(broad, 0, 1) ^ 2 + 0.05 * thin) * wild + 0.05 * (1 - wild)
		local a = math.exp(-out / length) * (0.42 + 0.3 * thin)
		a += math.exp(-out / 0.018) * skin -- the burning skin
		for _, h in arches do
			local dx, dy = x - h.x, y - h.y
			local up = dx * h.c + dy * h.s
			local side = -dx * h.s + dy * h.c - up * h.lean
			if up > -0.03 and up < h.tall * 1.4 and math.abs(side) < h.half * 1.6 then
				local d = math.sqrt((side / h.half) ^ 2 + (up / h.tall) ^ 2)
				local wide = 0.24 + 0.16 * math.noise(side * 40, up * 40, seed)
				local arch = math.exp(-((d - 1) / wide) ^ 2) * 0.55
				local veil = if d < 1 then 0.22 * d else 0
				a = math.max(a, (arch + veil) * (1 - 0.35 * math.clamp(up / h.tall, 0, 1)))
			end
		end
		a *= smooth(disc * 0.86, disc * 0.96, r) * (1 - smooth(1 - reach * 0.45, 1, r))
		return 1, 1, 1, math.clamp(a, 0, 1)
	end
end

-- A sun's face, wrapped round a ball: a few huge boiling cells parted by dark lanes, a fine
-- grain, dark spots, and a limb that falls from Centre through Edge to Rim. `Cells` sets how
-- strongly the cells show, `Scale` how many there are, `Spots` 0..1.
KINDS.face = function(opts)
	local centre: Color3, edge: Color3, rim: Color3 = opts.Centre, opts.Edge, opts.Rim or opts.Edge
	local seed, cells, scale, spots = opts.Seed or 7, opts.Cells or 1, opts.Scale or 2.1, opts.Spots or 0
	return function(x, y, r)
		if r >= 1 then return edge.R, edge.G, edge.B, 0 end
		local z = math.sqrt(1 - r * r)
		-- the surface point, pushed about by slow currents
		local wx = math.noise(x * 1.6 + seed, y * 1.6, z * 1.6) * 0.55
		local wy = math.noise(x * 1.6, y * 1.6 + seed, z * 1.6 + 4) * 0.55
		local px, py, pz = (x + wx) * scale, (y + wy) * scale, z * scale + seed
		local big = math.abs(math.noise(px, py, pz))
		local small = math.abs(math.noise(px * 2.3 + 5, py * 2.3, pz * 2.3))
		local grain = math.noise(px * 7, py * 7, pz * 7)
		local fine = math.noise(px * 15, py * 15, pz * 15)
		local boil = smooth(0, 0.34, big) * 0.62 + smooth(0, 0.4, small) * 0.38 -- 0 in the lanes
		local heat = 0.38 + 0.66 * z ^ 1.1
		heat += (boil - 0.68) * 0.42 * cells + grain * 0.10 * cells + fine * 0.05 * cells
		if spots > 0 then
			local dark = smooth(0.28, 0.62, math.noise(x * 3.4 - seed, y * 3.4 + 3, z * 3.4) + grain * 0.12)
			heat -= dark * spots * 0.45 * z
		end
		heat = math.clamp(heat, 0, 1.1)
		local cr, cg, cb
		if heat < 0.5 then
			local t = heat * 2
			t = t * t * (3 - 2 * t)
			cr, cg, cb = rim.R + (edge.R - rim.R) * t, rim.G + (edge.G - rim.G) * t, rim.B + (edge.B - rim.B) * t
		else
			local t = heat * 2 - 1
			cr, cg, cb = edge.R + (centre.R - edge.R) * t, edge.G + (centre.G - edge.G) * t, edge.B + (centre.B - edge.B) * t
		end
		return cr, cg, cb, 1 - smooth(opts.Soft or 0.91, 1, r) -- a soft edge: the crown starts inside it
	end
end

-- The wine hour's lower limb: white, strongest at the bottom of the disc (tinted wine in game).
KINDS.limb = function(_)
	return function(_, y, r)
		if r >= 1 then return 1, 1, 1, 0 end
		local t = math.clamp(y + 0.15, 0, 1) ^ 1.3
		return 1, 1, 1, t * (1 - smooth(0.93, 1, r))
	end
end

-- The moon: a ball of ink-silver rock lit from the sun's side. Its ground is a height field
-- (rolling highlands, sunk smooth seas, craters of every size with raised rims), so near the
-- line between day and night every rim throws its light and shade; a full moon shows the seas,
-- the bright rims and the splash of rays round one young crater. Earthshine lies on the dark side.
local BASINS = { -- the seas: middle x, y, half width, half height on the disc
	{ -0.30, -0.34, 0.36, 0.26 }, { -0.55, 0.06, 0.24, 0.30 }, { 0.16, -0.18, 0.26, 0.20 },
	{ 0.46, 0.08, 0.22, 0.16 }, { -0.12, 0.30, 0.20, 0.12 }, { 0.52, -0.52, 0.14, 0.12 },
}
KINDS.moon = function(opts)
	local lit = opts.Lit or 1
	local soft = opts.Soft or 0.975 -- where the edge begins to run out
	local tint: Color3, sea: Color3, earth: Color3, seed = opts.Tint, opts.Sea or opts.Tint, opts.Earth, opts.Seed or 5
	local a = math.acos(math.clamp(1 - 2 * lit, -1, 1))
	local lx, lz = math.sin(a), -math.cos(a)
	-- craters on the ball, many small ones and few large, sorted into a grid of the picture
	local count = opts.Craters or 90
	local rnd = randoms(seed, count * 3)
	local GRID = 8
	local bins: { [number]: { any } } = {}
	local function add(cx: number, cy: number, size: number, bright: number)
		local cz = math.sqrt(math.max(0, 1 - cx * cx - cy * cy))
		local c = { x = cx, y = cy, z = cz, r = size, bright = bright }
		local reach = size * 1.9
		for gy = math.floor((cy - reach + 1) / 2 * GRID), math.floor((cy + reach + 1) / 2 * GRID) do
			for gx = math.floor((cx - reach + 1) / 2 * GRID), math.floor((cx + reach + 1) / 2 * GRID) do
				local key = gy * GRID + gx
				local bin = bins[key]
				if not bin then
					bin = {}
					bins[key] = bin
				end
				table.insert(bin, c)
			end
		end
	end
	for i = 1, count do
		local t, h = rnd[i * 3 - 2] * 2 * math.pi, math.sqrt(rnd[i * 3 - 1]) * 0.96
		add(math.cos(t) * h, math.sin(t) * h, 0.016 + 0.075 * rnd[i * 3] ^ 6 + 0.022 * rnd[i * 3], 0.35)
	end
	local yx, yy = 0.24, 0.60 -- the young crater, low on the disc
	add(yx, yy, 0.05, 1)
	local earthR, earthG, earthB = earth.R * 0.16, earth.G * 0.16, earth.B * 0.16
	return function(x, y, r)
		if r >= 1 then return tint.R, tint.G, tint.B, 0 end
		local z = math.sqrt(1 - r * r)
		-- seas: a few broad joined basins, mostly on the upper left, with ragged shores
		local n1 = fbm(x * 4, y * 4, seed + 4, 3) + 0.4
		local shore = fbm(x * 3.4, y * 3.4, seed + 2, 4) * 0.42
		local swayX = math.noise(x * 2.1, y * 2.1, seed + 3) * 0.34 + math.noise(x * 6, y * 6, seed + 3) * 0.10
		local swayY = math.noise(x * 2.1, y * 2.1, seed + 6) * 0.34 + math.noise(x * 6, y * 6, seed + 6) * 0.10
		local basin = 0
		for _, b in BASINS do
			local bx, by = (x + swayX - b[1]) / b[3], (y + swayY - b[2]) / b[4]
			basin = math.max(basin, 1 - (bx * bx + by * by) * 0.5)
		end
		local seas = smooth(0.30, 0.90, basin + shore) * (0.72 + n1 * 0.5) * smooth(0.05, 0.3, z)
		-- slopes of the ground (the ball's own shape apart)
		local e = 0.012
		local rough = 0.028 * (1 - seas * 0.8)
		local n0 = fbm(x * 6, y * 6, seed + 9, 4)
		local gx = (fbm((x + e) * 6, y * 6, seed + 9, 4) - n0) / e * rough
		local gy = (fbm(x * 6, (y + e) * 6, seed + 9, 4) - n0) / e * rough
		local albedo = 0.92 + n0 * 0.22 - seas * 0.06
		local bin = bins[math.floor((y + 1) / 2 * GRID) * GRID + math.floor((x + 1) / 2 * GRID)]
		if bin then
			for _, c in bin do
				local dx, dy, dz = x - c.x, y - c.y, z - c.z
				local d = math.sqrt(dx * dx + dy * dy + dz * dz) / c.r
				if d < 1.9 and d > 0.02 then
					-- a bowl up to the rim at 1, then a skirt running out
					local slope = if d < 1 then d ^ 3 * 1.5 else -1.1 * math.exp(-(d - 1) * 3.2)
					slope *= 1 - smooth(1.5, 1.9, d)
					local depth = 0.42 * (1 - seas * 0.35)
					gx += dx / (c.r * d) * slope * depth
					gy += dy / (c.r * d) * slope * depth
					local k = (d - 1) / 0.22
					albedo += math.exp(-k * k) * 0.10 * c.bright - (if d < 0.85 then 0.05 * (1 - c.bright) else 0)
				end
			end
		end
		-- the splash round the young crater: uneven rays thinning out over half the face
		local dx, dy = x - yx, y - yy
		local away = math.sqrt(dx * dx + dy * dy)
		if away > 0.03 and away < 1.1 then
			local ux, uy = dx / away, dy / away
			local ray = math.noise(ux * 5.2, uy * 5.2, seed + 0.3) + math.noise(ux * 13, uy * 13, seed + 0.8) * 0.5
			ray = smooth(0.05, 0.6, ray) * math.clamp(0.45 + math.noise(x * 5, y * 5, seed) * 1.1, 0, 1)
			albedo += ray * 0.20 * (1 - smooth(0.05, 0.95, away)) + 0.10 * math.exp(-away / 0.07)
		end
		-- light
		local nx, ny, nz = x - gx, y - gy, z
		local m = math.sqrt(nx * nx + ny * ny + nz * nz)
		local ball = x * lx + z * lz
		local facing = (nx * lx + nz * lz) / m
		local day = smooth(-0.03, 0.10, ball)
		-- the moon is flat-bright, not a shaded ball; relief shows where the light comes low
		local low = 1 - smooth(0.15, 0.85, ball)
		local v = (0.95 + (facing - ball) * (0.35 + 1.1 * low)) * (0.62 + 0.38 * smooth(0, 0.55, ball))
		v = math.clamp(v, 0, 1.12) * math.clamp(albedo, 0, 1.15) * day
		local dark = (1 - day) * (0.55 + 0.45 * albedo)
		local s = math.clamp(seas * 0.9, 0, 1)
		return (tint.R + (sea.R - tint.R) * s) * v + earthR * dark,
			(tint.G + (sea.G - tint.G) * s) * v + earthG * dark,
			(tint.B + (sea.B - tint.B) * s) * v + earthB * dark,
			(1 - smooth(soft, 1, r)) * (0.5 + 0.5 * day)
	end
end

-- A star: a round heart `Core` wide (share of the picture) that runs out softly. White, tinted in game.
KINDS.star = function(opts)
	local core = opts.Core or 0.5
	return function(_, _, r)
		return 1, 1, 1, 1 - smooth(core, 1, r)
	end
end

-- The glow round a star: bright close to it, gone long before the edge.
KINDS.starGlow = function(_)
	return function(_, _, r)
		return 1, 1, 1, math.clamp(0.75 * math.exp(-r * r / 0.03) + 0.3 * math.exp(-r / 0.22), 0, 1) * (1 - smooth(0.55, 1, r))
	end
end

-- The eight-pointed light of the brightest stars: four long hair-thin points, four short ones between.
KINDS.starPoints = function(_)
	return function(x, y, r)
		if r >= 1 then return 1, 1, 1, 0 end
		local function point(along: number, across: number, long: number): number
			local t = 1 - math.abs(along) / long
			if t <= 0 then return 0 end
			return t ^ 2.4 * math.exp(-(across / (0.012 + 0.03 * t)) ^ 2)
		end
		local d = math.sqrt(0.5)
		local u, v = (x + y) * d, (x - y) * d
		local a = math.max(point(x, y, 1), point(y, x, 1), point(u, v, 0.5) * 0.8, point(v, u, 0.5) * 0.8)
		return 1, 1, 1, a
	end
end

SkyPainter.KINDS = KINDS

function SkyPainter.job(kind: string, size: number, opts: Opts?): Job
	local make = KINDS[kind]
	assert(make, "[SkyPainter] unknown kind " .. kind)
	return {
		kind = kind,
		size = size,
		buffer = buffer.create(size * size * 4),
		row = 0,
		pixel = make(opts or {}),
	}
end

local function byte(v: number): number
	return math.floor(math.clamp(v, 0, 1) * 255 + 0.5)
end

-- Paints rows until os.clock() passes `deadline` (at least one row). True when finished.
function SkyPainter.step(job: Job, deadline: number): boolean
	local n, buf, pixel = job.size, job.buffer, job.pixel
	while job.row < n do
		local py = job.row
		local y = (py + 0.5) / n * 2 - 1
		local o = py * n * 4
		for px = 0, n - 1 do
			local x = (px + 0.5) / n * 2 - 1
			local cr, cg, cb, ca = pixel(x, y, math.sqrt(x * x + y * y))
			buffer.writeu8(buf, o, byte(cr))
			buffer.writeu8(buf, o + 1, byte(cg))
			buffer.writeu8(buf, o + 2, byte(cb))
			buffer.writeu8(buf, o + 3, byte(ca))
			o += 4
		end
		job.row += 1
		if os.clock() > deadline then break end
	end
	return job.row >= n
end

return SkyPainter
