--!strict
--!native
-- Purpose: paints the sea's three small pictures once: brush strokes for the water, lace for the foam (no uploads).
-- Dependencies: none (pixel buffers only). All tile without a seam.
-- Public: strokes(size, seed, mean brightness, depth) -> buffer, lace(size, seed) -> buffer, swell(size, seed, dark) -> buffer. RGBA, 8 bits, row by row.

local SeaPaint = {}

local floor, max, min, clamp, sqrt = math.floor, math.max, math.min, math.clamp, math.sqrt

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

function SeaPaint.strokes(size: number, seed: number, mean: number, depth: number): buffer
	local rng = Random.new(seed)
	local long, short, wide = noise(rng, 7, 22), noise(rng, 17, 60), noise(rng, 4, 4)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local tone = mean + (0.13 * long(u, v) + 0.06 * short(u, v) + 0.09 * wide(u, v)) * depth
			local c = floor(clamp(tone, 0, 1) * 255 + 0.5)
			buffer.writeu32(out, (y * size + x) * 4, 0xFF000000 + c * 0x010101)
		end
		if y % 32 == 31 then
			rest()
		end
	end
	return out
end

-- Cells of open water in threads of foam: bright where two cells meet.
function SeaPaint.lace(size: number, seed: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ, thin, patch, streak = noise(rng, 6, 6), noise(rng, 6, 6), noise(rng, 9, 9), noise(rng, 23, 23), noise(rng, 14, 48)
	local function cells(n: number): (number, number) -> number
		local jx, jz = table.create(n * n, 0), table.create(n * n, 0)
		for i = 1, n * n do
			jx[i], jz[i] = rng:NextNumber(), rng:NextNumber()
		end
		return function(u: number, v: number): number
			local x, z = u * n, v * n
			local ix, iz = floor(x), floor(z)
			local best, second = 9, 9
			for dz = -1, 1 do
				for dx = -1, 1 do
					local i = ((iz + dz) % n) * n + (ix + dx) % n + 1
					local ex, ez = ix + dx + jx[i] - x, iz + dz + jz[i] - z
					local d = sqrt(ex * ex + ez * ez)
					if d < best then
						best, second = d, best
					elseif d < second then
						second = d
					end
				end
			end
			return second - best
		end
	end
	local big, small = cells(11), cells(22)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu, bv = u + bendX(u, v) * 0.03, v + bendZ(u, v) * 0.03
			local a = max(0.9 * (1 - min(big(bu, bv) / 0.34, 1)) ^ 1.3, 0.7 * (1 - min(small(bu, bv) / 0.34, 1)) ^ 1.3)
			local torn = clamp(0.55 + 0.8 * thin(u, v) + 0.45 * patch(u, v), 0, 1) -- threads break off, nothing repeats
			a = clamp((a + 0.5 * clamp(streak(u, v) * 1.4 - 0.2, 0, 1)) * torn * 1.25, 0, 1)
			a = 0.22 + 0.78 * a -- a milky ground between the threads, so thick foam reads as one white mass
			buffer.writeu32(out, (y * size + x) * 4, floor(a * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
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
