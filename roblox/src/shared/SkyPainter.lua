--!strict
-- Elysium: Ringbearers — paints the sky bodies' images (suns, moon) into pixel buffers, a few rows at a time.
-- Dependencies: none (pure Luau: math, buffer). SkySystem turns the buffers into EditableImages.
-- API: SkyPainter.job(kind, size, opts) -> Job; SkyPainter.step(job, deadline) -> done; SkyPainter.KINDS.
--
-- Every picture is n x n RGBA8, centred, radius 1 at the image edge. Shapes that are
-- tinted in game (bloom, rays, ring, flares, wine limb) are painted white with their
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

-- A soft ring of light at radius `At`.
KINDS.ring = function(opts)
	local at, width = opts.At or 0.9, opts.Width or 0.09
	return function(_, _, r)
		local d = (r - at) / width
		return 1, 1, 1, math.exp(-d * d)
	end
end

-- Small arcs of light standing off the giant's rim (its flares).
KINDS.flares = function(opts)
	local count = opts.Count or 4
	local rnd = randoms(opts.Seed or 11, count * 3)
	local arcs = table.create(count)
	for i = 1, count do
		arcs[i] = {
			at = rnd[i * 3 - 2] * 2 * math.pi,
			span = 0.12 + rnd[i * 3 - 1] * 0.18,
			height = 0.04 + rnd[i * 3] * 0.05,
		}
	end
	return function(x, y, r)
		if r < 0.66 or r > 0.9 then return 1, 1, 1, 0 end
		local ang = math.atan2(y, x)
		local a = 0
		for _, arc in arcs do
			local d = angleGap(ang, arc.at)
			if d < arc.span then
				local top = 0.72 + arc.height * math.sqrt(math.max(0, 1 - (d / arc.span) ^ 2))
				local k = (r - top) / 0.022
				a = math.max(a, math.exp(-k * k))
			end
		end
		return 1, 1, 1, a * smooth(0.68, 0.72, r)
	end
end

-- A sun's face: soft swirling plasma, centre colour to edge colour, a glowing edge.
KINDS.face = function(opts)
	local centre: Color3, edge: Color3, seed = opts.Centre, opts.Edge, opts.Seed or 7
	return function(x, y, r)
		if r >= 1 then return 0, 0, 0, 0 end
		local z = math.sqrt(math.max(0, 1 - r * r))
		local wx = fbm(x * 2.5 + 7, y * 2.5, seed, 3) * 0.6
		local wy = fbm(x * 2.5, y * 2.5 - 5, seed + 1, 3) * 0.6
		local swirl = fbm((x + wx) * 4, (y + wy) * 4, seed + 2, 4)
		local fine = math.noise(x * 24, y * 24, seed + 0.5) * 0.5
		local v = 0.86 + 0.18 * z ^ 0.8 + swirl * 0.1 + fine * 0.03
		local t = math.clamp(z ^ 0.9 + swirl * 0.25, 0, 1)
		local g = (r - 0.97) / 0.05
		local glow = math.exp(-g * g) * 0.12
		local cr = (edge.R + (centre.R - edge.R) * t) * v + glow
		local cg = (edge.G + (centre.G - edge.G) * t) * v + glow
		local cb = (edge.B + (centre.B - edge.B) * t) * v + glow
		return cr, cg, cb, 1 - smooth(0.93, 1, r)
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

-- The moon: ink-silver, soft seas, craters lit from the sun's side, six faint rays from
-- one young crater, earthshine (a faint tide blue) on the dark side.
KINDS.moon = function(opts)
	local lit = opts.Lit or 1
	local tint: Color3, earth: Color3, seed = opts.Tint, opts.Earth, opts.Seed or 5
	local a = math.acos(math.clamp(1 - 2 * lit, -1, 1))
	local lx, lz = math.sin(a), -math.cos(a)
	local rnd = randoms(seed, 14 * 3)
	local craters = table.create(14)
	for i = 1, 14 do
		craters[i] = { x = rnd[i * 3 - 2] * 1.7 - 0.85, y = rnd[i * 3 - 1] * 1.7 - 0.85, r = 0.03 + rnd[i * 3] * 0.07 }
	end
	local rays = table.create(6)
	for k = 0, 5 do
		local t = k / 11 * 2 * math.pi + 0.3
		rays[k + 1] = { c = math.cos(t), s = math.sin(t) }
	end
	local earthR, earthG, earthB = earth.R * 0.16, earth.G * 0.16, earth.B * 0.16
	return function(x, y, r)
		if r >= 1 then return 0, 0, 0, 0 end
		local z = math.sqrt(math.max(0, 1 - r * r))
		local light = smooth(-0.05, 0.12, x * lx + z * lz)
		local albedo = 0.9 - smooth(0, 0.25, fbm(x * 2 + 1.3, y * 2 - 0.7, seed, 5)) * 0.28
		for _, c in craters do
			local dx, dy = x - c.x, y - c.y
			if math.abs(dx) < c.r * 1.8 and math.abs(dy) < c.r * 1.8 then
				local d = math.sqrt(dx * dx + dy * dy) / c.r
				local side = math.clamp(dx * lx / c.r, -1, 1)
				local e = (d - 1) / 0.25
				albedo += -(1 - smooth(0.6, 1, d)) * 0.05 + math.exp(-e * e) * (0.03 + 0.05 * side)
			end
		end
		local dx, dy = x + 0.35, y - 0.42
		local d = math.sqrt(dx * dx + dy * dy)
		if d < 0.75 then
			local ray = 0
			for _, k in rays do
				local across = math.abs(-k.s * dx + k.c * dy) / 0.012
				if across < 3 and k.c * dx + k.s * dy > 0 then ray = math.max(ray, math.exp(-across * across)) end
			end
			albedo += ray * 0.06 * (1 - smooth(0.05, 0.75, d))
		end
		albedo = math.clamp(albedo + math.noise(x * 14, y * 14, seed + 0.4) * 0.04, 0, 1)
		local v = albedo * (0.8 + 0.2 * z)
		local dark = (1 - light) * (0.6 + 0.4 * albedo)
		return tint.R * light * v + earthR * dark,
			tint.G * light * v + earthG * dark,
			tint.B * light * v + earthB * dark,
			(1 - smooth(0.975, 1, r)) * (0.55 + 0.45 * light)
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
