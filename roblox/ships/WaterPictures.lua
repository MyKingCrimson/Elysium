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
local function bubbles(u: number, v: number, many: number, layer: number): number
	local x, y = u * many, v * many
	local X, Y = floor(x), floor(y)
	local one, two = 9, 9
	for j = Y - 1, Y + 1 do
		local row = j % many * LATTICE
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
		local bu, bv = u + 0.03 * (grain(u, v, 12, 3) - 0.5), v + 0.03 * (grain(u, v, 12, 29) - 0.5)
		local patch = grain(bu, bv, 4, 11) * 0.5 + grain(bu, bv, 9, 17) * 0.5
		local field = 0.95 * patch + 0.34 * bubbles(bu, bv, 13, 5) + 0.24 * bubbles(bu, bv, 35, 37) + 0.14 * grain(bu, bv, 64, 23)
		local solid = clamp((field - from) / over, 0, 1)
		local lump = grain(bu, bv, 24, 9) * 0.6 + grain(bu, bv, 60, 1) * 0.4
		writeu32(out, (y * size + x) * 4, dot(0.84 + 0.24 * lump, solid * solid * (3 - 2 * solid) * (0.86 + 0.14 * lump)))
	end
end

-- Four patches of spray, two by two. Above: ragged white that ends in drops. Below: a scatter of single drops.
local function spray(out: buffer, y: number)
	local size = WaterPictures.Spray
	local half = size // 2
	local b = (y % half + 0.5) / half * 2 - 1
	for x = 0, size - 1 do
		local a = (x % half + 0.5) / half * 2 - 1
		local twin = (x // half) * 7.3 + (y // half) * 3.1
		local r = sqrt(a * a + b * b)
		local broad, fine = 0.5 + noise(a * 2.6 + twin, b * 1.6, 9.3), 0.5 + 0.65 * noise(a * 11 + twin, b * 8, 3.7) + 0.5 * noise(a * 23 + twin, b * 17, 5.1)
		local solid
		if y < half then
			solid = clamp((broad * 0.55 + fine * 0.8 - 0.1 - r * 0.72) / 0.28, 0, 1)
		else
			solid = clamp((fine * 1.25 + broad * 0.25 - 0.62 - r * 0.3) / 0.12, 0, 1)
		end
		writeu32(out, (y * size + x) * 4, dot(0.86 + 0.28 * fine * broad, solid * clamp((1 - r) / 0.2, 0, 1) * 0.94))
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
