--!strict
--!native
-- Purpose: paints the sea's small pictures once: brush strokes for the water, lace for the foam, a soft glow (no uploads).
-- Dependencies: none (pixel buffers only). All tile without a seam.
-- Public: glow(size) -> buffer, ripples(size, seed, mean brightness, depth) -> buffer, lace(size, seed) -> buffer, swell(size, seed, dark) -> buffer. RGBA, 8 bits, row by row.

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

-- A value in clear steps with narrow soft edges, as a brush leaves them.
local function stepped(value: number, steps: number, edge: number): number
	local v = value * steps
	local n = floor(v)
	return (n + clamp((v - n - 0.5) / edge + 0.5, 0, 1)) / steps
end

-- Broad brush strokes in a few quiet tones, bent like water. Painted, not photographed: no net of fine ripples.
function SeaPaint.ripples(size: number, seed: number, mean: number, depth: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ = noise(rng, 5, 5), noise(rng, 6, 6)
	local wash, stroke, stroke2, hair, patch = noise(rng, 3, 4), noise(rng, 5, 13), noise(rng, 9, 22), noise(rng, 14, 90), noise(rng, 4, 4)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu, bv = u + 0.03 * bendX(u, v), v + 0.05 * bendZ(u, v)
			local bristle = hair(bu, bv)
			-- the bristles fray the edges of a stroke
			local under = clamp(0.5 + 0.55 * wash(bu, bv) + 0.35 * stroke(bu, bv) + 0.04 * bristle, 0, 1)
			local over = clamp(0.5 + 0.8 * stroke2(bu, bv) + 0.3 * patch(u, v) + 0.06 * bristle, 0, 1)
			local light = clamp((over - 0.74) / 0.03, 0, 1) -- single light strokes on top, where the paint was thick
			local tone = mean + (0.3 * (stepped(under, 4, 0.1) - 0.5) + 0.07 * light + 0.012 * bristle) * depth
			local c = floor(clamp(tone, 0, 1) * 255 + 0.5)
			buffer.writeu32(out, (y * size + x) * 4, 0xFF000000 + c * 0x010101)
		end
		if y % 16 == 15 then
			rest()
		end
	end
	return out
end

-- Painted foam: bent bands round holes of open water, thickening into clumps, gone in other places, all with a clear edge.
function SeaPaint.lace(size: number, seed: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ, curlX, curlZ = noise(rng, 5, 5), noise(rng, 5, 5), noise(rng, 17, 17), noise(rng, 17, 17)
	local wide, wide2, thin, thin2, patch, clump, grain = noise(rng, 8, 9), noise(rng, 13, 12), noise(rng, 14, 15), noise(rng, 19, 18), noise(rng, 6, 6), noise(rng, 15, 15), noise(rng, 53, 53)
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
			-- two coats of white: a thin one, and a full one with a clear edge
			foam = 0.03 + 0.25 * clamp((foam - 0.2) / 0.08, 0, 1) + 0.72 * clamp((foam - 0.5) / 0.08, 0, 1)
			buffer.writeu32(out, (y * size + x) * 4, floor(foam * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
		end
		if y % 8 == 7 then
			rest()
		end
	end
	return out
end

-- A round glow that fades out to its rim, white: SeaHeart gives it the colour.
function SeaPaint.glow(size: number): buffer
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = (x + 0.5) / size * 2 - 1, (y + 0.5) / size * 2 - 1
			local far = clamp(math.sqrt(u * u + v * v), 0, 1)
			local light = (1 - far * far * (3 - 2 * far)) ^ 1.5
			buffer.writeu32(out, (y * size + x) * 4, floor(light * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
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
