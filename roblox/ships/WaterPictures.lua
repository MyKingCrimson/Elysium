--!strict
--!native
--!optimize 2
-- Purpose: the pictures worn by all water round the hulls, painted once and shared by every ship: closed foam and the web it opens into (the same pattern, so that one grows out of the other), patches of spray, and the faint streaks in thrown water. Plain numbers, no instances.
-- Dependencies: none.
-- Public: Lace, Web, Spray, Glass = dots across; paint(name, out, row) fills one row (from 0) of a picture, 4 bytes a dot, so that the work can be spread over many frames.

local floor, sqrt, clamp, min, noise = math.floor, math.sqrt, math.clamp, math.min, math.noise
local writeu32 = buffer.writeu32

local WaterPictures = { Lace = 256, Web = 256, Spray = 128, Glass = 64 }

-- Places and numbers for noise that joins up with itself.
local LATTICE = 64
local dice = table.create(LATTICE * LATTICE * 2, 0)
do
	local seed = 7
	for i = 1, #dice do
		seed = (seed * 16807) % 2147483647
		dice[i] = seed / 2147483647
	end
end

local function grain(u: number, v: number, many: number, layer: number): number -- u, v in 0..1, many cells across (64 at most)
	local x, y = u * many, v * many
	local X, Y = floor(x), floor(y)
	local f, e = x - X, y - Y
	f, e = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
	local x0, x1, y0, y1 = X % many + layer, (X + 1) % many + layer, Y % many * LATTICE, (Y + 1) % many * LATTICE
	local a, b, c, d = dice[y0 + x0 % LATTICE + 1], dice[y0 + x1 % LATTICE + 1], dice[y1 + x0 % LATTICE + 1], dice[y1 + x1 % LATTICE + 1]
	return (a + (b - a) * f) * (1 - e) + (c + (d - c) * f) * e
end

-- 1 on the border between two bubbles, 0 in the middle of one.
local function bubbles(u: number, v: number, many: number, long: number, layer: number): number -- long: how many lie one behind the other, fewer makes them long
	local x, y = u * many, v * long
	local X, Y = floor(x), floor(y)
	local one, two = 9, 9
	for j = Y - 1, Y + 1 do
		local row = j % long * LATTICE
		for i = X - 1, X + 1 do
			local at = row + (i % many + layer) % LATTICE + 1
			local dx, dy = i + 0.15 + 0.7 * dice[at] - x, j + 0.15 + 0.7 * dice[at + LATTICE * LATTICE] - y
			local d = dx * dx + dy * dy
			if d < one then
				one, two = d, one
			elseif d < two then
				two = d
			end
		end
	end
	return 1 - min((sqrt(two) - sqrt(one)) * 1.7, 1)
end

local function dot(white: number, solid: number): number
	return floor(255 * clamp(white, 0, 1)) * 0x010101 + floor(255 * clamp(solid, 0, 1)) * 0x1000000
end

-- Foam: closed in patches, round holes beside them, thin lines between; white through and through, so that no edge turns grey.
local function lace(out: buffer, y: number, from: number, over: number)
	local size = WaterPictures.Lace
	local v = y / size
	for x = 0, size - 1 do
		local u = x / size
		local wu, wv = grain(u, v, 5, 41) - 0.5, grain(u, v, 5, 53) - 0.5 -- pulled about, so that no net is even
		local bu, bv = u + 0.11 * wu + 0.03 * (grain(u, v, 12, 3) - 0.5), v + 0.11 * wv + 0.03 * (grain(u, v, 12, 29) - 0.5)
		local patch = grain(bu, bv, 4, 11) * 0.6 + grain(bu, bv, 9, 17) * 0.4
		local wide = clamp((grain(u, v, 6, 7) - 0.38) * 5, 0, 1) -- here large holes, there small ones
		local holes = bubbles(bu, bv, 9, 3, 5) * wide + bubbles(bu, bv, 19, 6, 37) * (1 - wide)
		local field = 0.8 * patch + 0.5 * holes + 0.1 * bubbles(bu, bv, 40, 14, 19) + 0.16 * grain(bu, bv, 64, 23)
		local solid = clamp((field - from) / over, 0, 1)
		local lump = grain(bu, bv, 24, 9) * 0.6 + grain(bu, bv, 60, 1) * 0.4
		writeu32(out, (y * size + x) * 4, dot(0.84 + 0.24 * lump, solid * solid * (3 - 2 * solid) * (0.86 + 0.14 * lump)))
	end
end

-- Four patches of spray, two by two, drawn along the way they fly (up in the picture). Above: torn strands with holes between them. Below: thinner strands and a few big drops.
local function spray(out: buffer, y: number)
	local size = WaterPictures.Spray
	local half = size // 2
	local b = (y % half + 0.5) / half * 2 - 1
	local low = y >= half
	for x = 0, size - 1 do
		local a = (x % half + 0.5) / half * 2 - 1
		local twin = (x // half) * 7.3 + (low and 3.1 or 0)
		local bent = a + 0.28 * noise(b * 1.7 + twin, 2.2, 5.5) + 0.1 * noise(b * 5 + twin, a * 3, 8.5)
		local r = sqrt(a * a + b * b)
		local strand = 0.5 + 0.85 * noise(bent * 5.5 + twin, b * 1.1, 9.3) + 0.3 * noise(bent * 13 + twin, b * 2.6, 3.7)
		local bits = noise(a * 15 + twin, b * 13, 5.1)
		local solid = clamp((strand + 0.5 * bits - (low and 0.42 or 0.2) - r * r * 0.5) / 0.34, 0, 1)
		if low then
			for k = 1, 9 do
				local q = (k + x // half * 9) * 2
				local dx, dy = a - (dice[q + 40] * 1.7 - 0.85), b - (dice[q + 41] * 1.7 - 0.85)
				local big = 0.035 + 0.07 * dice[q + 90]
				solid = math.max(solid, clamp((big - sqrt(dx * dx + dy * dy * 0.45)) / 0.03, 0, 1))
			end
		end
		writeu32(out, (y * size + x) * 4, dot(0.82 + 0.3 * strand, solid * clamp((1 - r) / 0.16, 0, 1) * (0.72 + 0.22 * clamp(strand, 0, 1))))
	end
end

-- Whole water: nearly even, with long soft streaks the way it flies.
local function glass(out: buffer, y: number)
	local size = WaterPictures.Glass
	for x = 0, size - 1 do
		local u, v = x / size, y / size
		writeu32(out, (y * size + x) * 4, dot(0.72 + 0.2 * grain(u, v, 8, 21) + 0.16 * grain(u, v, 16, 41), 1))
	end
end

function WaterPictures.paint(name: string, out: buffer, row: number)
	if name == "Lace" then
		lace(out, row, 0.72, 0.14)
	elseif name == "Web" then
		lace(out, row, 0.88, 0.12)
	elseif name == "Spray" then
		spray(out, row)
	else
		glass(out, row)
	end
end

return WaterPictures
