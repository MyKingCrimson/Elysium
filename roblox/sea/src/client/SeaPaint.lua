--!strict
--!native
-- Purpose: paints the sea's small pictures once: ripples and their relief for the water, lace for the foam (no uploads).
-- Dependencies: none (pixel buffers only). All tile without a seam.
-- Public: veil(ripples) -> buffer, shine(size, seed, smooth, rough) -> buffer, relief(size, frames, seed, slope, down) -> { pictures = normal maps of a loop, ready = how many are painted, painter };
-- ripples(size, seed, mean brightness, depth) -> buffer, lace(size, seed) -> buffer, swell(size, seed, dark) -> buffer. RGBA, 8 bits, row by row.

local SeaPaint = {}

local floor, max, clamp, abs = math.floor, math.max, math.clamp, math.abs

-- Smooth noise that repeats after px by pz cells.
local function noise(rng: Random, px: number, pz: number): (number, number) -> number
	local grid = table.create(px * pz, 0)
	for i = 1, px * pz do
		grid[i] = rng:NextNumber(-1, 1)
	end
	return function(u: number, v: number): number
		local x, z = u * px, v * pz
		local ix, iz = floor(x), floor(z)
		local fx, fz = x - ix, z - iz
		fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
		local x0, x1, z0, z1 = ix % px, (ix + 1) % px, (iz % pz) * px, ((iz + 1) % pz) * px
		local a = grid[z0 + x0 + 1] + (grid[z0 + x1 + 1] - grid[z0 + x0 + 1]) * fx
		local b = grid[z1 + x0 + 1] + (grid[z1 + x1 + 1] - grid[z1 + x0 + 1]) * fx
		return a + (b - a) * fz
	end
end

local function rest()
	task.wait() -- the pictures are painted over a few frames while the game loads
end

-- Two sizes of ripples, crests a little longer than wide, that come and go in patches. Brush-like, without a grain in one direction.
function SeaPaint.ripples(size: number, seed: number, mean: number, depth: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ, patch = noise(rng, 7, 7), noise(rng, 7, 7), noise(rng, 5, 5)
	local big, bigger, small, smaller = noise(rng, 9, 15), noise(rng, 15, 11), noise(rng, 29, 47), noise(rng, 43, 37)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu, bv = u + 0.035 * bendX(u, v), v + 0.035 * bendZ(u, v)
			-- 1 - |noise| makes round backs that meet in thin crests, as water does
			local broad = 0.5 - abs(big(bu, bv) + 0.6 * bigger(bu, bv)) * 1.3
			local fine = 0.47 - abs(small(bu, bv) + 0.7 * smaller(bu, bv)) * 1.2
			local here = 0.5 + 0.5 * clamp(0.5 + 1.2 * patch(u, v), 0, 1)
			local tone = mean + (0.2 * broad + 0.13 * fine * here) * depth
			local c = floor(clamp(tone, 0, 1) * 255 + 0.5)
			buffer.writeu32(out, (y * size + x) * 4, 0xFF000000 + c * 0x010101)
		end
		if y % 32 == 31 then
			rest()
		end
	end
	return out
end

-- The same ripples as a dark veil: laid over a colour it does what multiplying by the picture does.
function SeaPaint.veil(ripples: buffer): buffer
	local out = buffer.create(buffer.len(ripples))
	for at = 0, buffer.len(ripples) - 4, 4 do
		buffer.writeu32(out, at, (255 - buffer.readu8(ripples, at)) * 0x1000000)
	end
	return out
end

-- Patches the wind has roughened between smoother water: a roughness map.
function SeaPaint.shine(size: number, seed: number, smooth: number, rough: number): buffer
	local rng = Random.new(seed)
	local wide, torn = noise(rng, 4, 5), noise(rng, 13, 11)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local wind = clamp(0.5 + 0.9 * wide(u, v) + 0.4 * torn(u, v), 0, 1)
			buffer.writeu32(out, (y * size + x) * 4, 0xFF000000 + floor((smooth + (rough - smooth) * wind) * 255 + 0.5) * 0x010101)
		end
	end
	return out
end

-- Small waves crossing each other, as normal maps: x to the right, y down the picture. Every wave fits the picture and the loop a whole number of times,
-- so there is no seam in either. The first moment is ready at once, the others follow over the next frames.
function SeaPaint.relief(size: number, frames: number, seed: number, slope: number, down: boolean): { pictures: { buffer }, ready: number, painter: thread? }
	local rng = Random.new(seed)
	local TURN = 1024
	local cosine = table.create(TURN, 0)
	for i = 1, TURN do
		cosine[i] = math.cos((i - 1) / TURN * 2 * math.pi)
	end
	-- long ones run with the wind, short ones every way; short waves turn more often in one loop
	local waves: { { kx: number, kz: number, x: number, z: number, phase: number, turns: number } } = {}
	local sum = 0
	for i = 1, 26 do
		local k = 3 * 1.09 ^ (i - 1)
		local angle = 0.55 + rng:NextNumber(-1, 1) * (0.8 + i * 0.09)
		local kx, kz = math.round(k * math.cos(angle)), math.round(k * math.sin(angle))
		local long = math.max(math.sqrt(kx * kx + kz * kz), 1)
		local steep = (0.6 + 0.8 * rng:NextNumber()) * (3 / long) ^ 0.45
		sum += steep * steep / 2
		waves[i] = { kx = kx, kz = kz, x = kx / long * steep, z = kz / long * steep, phase = rng:NextInteger(0, TURN - 1), turns = math.max(math.round(math.sqrt(long) * 0.5), 1) }
	end
	local strength = slope / math.sqrt(sum)
	-- calmer and livelier places, so that the repeats don't line up like cloth
	local wide, torn = noise(rng, 3, 4), noise(rng, 8, 7)
	local gust = table.create(size * size, 0)
	for i = 0, size * size - 1 do
		local u, v = i % size / size, i // size / size
		gust[i + 1] = clamp(0.95 + 0.7 * wide(u, v) + 0.45 * torn(u, v), 0.35, 1.6)
	end
	local scale = TURN / size
	local tilt = if down then -strength else strength
	local out: { buffer } = {}
	local loop = { pictures = out, ready = 1, painter = nil :: thread? }
	for f = 1, frames do
		out[f] = buffer.create(size * size * 4)
	end
	local function draw(f: number)
		local picture = out[f]
		for y = 0, size - 1 do
			for x = 0, size - 1 do
				local sx, sz = 0, 0
				for _, w in waves do
					local c = cosine[((w.kx * x + w.kz * y) * scale + w.phase - w.turns * (f - 1) * TURN / frames) // 1 % TURN + 1]
					-- crests narrower than troughs
					c += 0.3 * c * math.abs(c)
					sx += w.x * c
					sz += w.z * c
				end
				local force = gust[y * size + x + 1]
				sx, sz = sx * strength * force, sz * tilt * force
				local m = 127 / math.sqrt(1 + sx * sx + sz * sz)
				buffer.writeu32(picture, (y * size + x) * 4, 0xFF000000 + floor(127.5 + m) * 0x10000 + floor(127.5 + sz * m) * 0x100 + floor(127.5 - sx * m))
			end
			if y % 8 == 7 then
				rest()
			end
		end
	end
	draw(1)
	loop.painter = task.spawn(function()
		for f = 2, frames do
			draw(f)
			loop.ready = f
		end
	end)
	return loop
end

-- Marbled foam: thin bent threads round holes of open water, thickening into clumps, gone in other places.
function SeaPaint.lace(size: number, seed: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ, curlX, curlZ = noise(rng, 5, 5), noise(rng, 5, 5), noise(rng, 17, 17), noise(rng, 17, 17)
	local wide, wide2, thin, thin2, patch, clump, grain = noise(rng, 8, 9), noise(rng, 13, 12), noise(rng, 21, 23), noise(rng, 31, 29), noise(rng, 6, 6), noise(rng, 15, 15), noise(rng, 53, 53)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu = u + 0.05 * bendX(u, v) + 0.012 * curlX(u, v)
			local bv = v + 0.05 * bendZ(u, v) + 0.012 * curlZ(u, v)
			-- where a soft noise passes through zero lies a thread
			local a = max(1 - abs(wide(bu, bv) + 0.6 * wide2(bu, bv)) / 0.2, 0)
			local b = max(1 - abs(thin(bu, bv) + 0.6 * thin2(bu, bv)) / 0.24, 0)
			local torn = clamp(0.68 + 0.9 * patch(u, v) + 0.5 * clump(bu, bv), 0, 1)
			local mass = clamp(1.3 * clump(bu, bv) + 0.8 * patch(u, v) + 0.35 * grain(u, v) - 0.22, 0, 1)
			local foam = clamp((0.8 * a + 0.6 * b) * torn + 0.75 * mass, 0, 1)
			foam = 0.16 + 0.84 * foam -- a milky ground between the threads, so thick foam reads as one white mass
			buffer.writeu32(out, (y * size + x) * 4, floor(foam * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
		end
		if y % 16 == 15 then
			rest()
		end
	end
	return out
end

-- Long lines of swell seen from far away, dark on clear: it is laid over the flat pieces' own colour.
function SeaPaint.swell(size: number, seed: number, dark: number): buffer
	local rng = Random.new(seed)
	local lines, broken, cloud, bend = noise(rng, 5, 26), noise(rng, 13, 40), noise(rng, 3, 3), noise(rng, 4, 4)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local w = v + bend(u, v) * 0.02
			local tone = clamp(0.42 + 0.55 * lines(u, w) + 0.3 * broken(u, w) + 0.5 * cloud(u, v), 0, 1)
			buffer.writeu32(out, (y * size + x) * 4, floor(tone * dark * 255 + 0.5) * 0x1000000)
		end
		if y % 32 == 31 then
			rest()
		end
	end
	return out
end

return SeaPaint
