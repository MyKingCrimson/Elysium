--!strict
--!native
-- Purpose: the living lights of the roof: where each hangs, how brightly it burns at a moment. Numbers only, the same on every screen, no instances.
-- Dependencies: none (Below.Roof.Stars is handed in). Public: new(cfg) -> field; field:around(x, z, most, rest) -> { Light }, biggest first;
-- field:patches(x, z) -> { { x, z, wide, thick } }, the haze of light along the rivers;
-- field:place(light, now) moves a light of kind "body" with the shape; field:glow(light, now) -> 0..1, twinkling, currents, rings and the dark shape that passes included; field:shape(x, z, now) -> x, z of its head and its direction (shorter than 1 while it comes and goes), or nil.
export type Light = { id: number, x: number, y: number, z: number, size: number, colour: any, p: number, w: number, far: number, hang: number, kind: string, [string]: any }
local Stars = {}
Stars.__index = Stars
local sin, cos, floor, sqrt, abs, max, min, exp, TAU = math.sin, math.cos, math.floor, math.sqrt, math.abs, math.max, math.min, math.exp, math.pi * 2

-- a number of its own for each place: 0..1
local function hash(a: number, b: number, c: number): number
	local n = bit32.bxor(bit32.bor(floor(a) * 73856093 % 4294967296, 0), bit32.bor(floor(b) * 19349663 % 4294967296, 0), bit32.bor(floor(c) * 83492791 % 4294967296, 0))
	n = bit32.bxor(n, bit32.rshift(n, 15)) % 65536 * 40503 + bit32.rshift(n, 16) * 30011 + 12345
	n = bit32.bxor(n % 4294967296, bit32.rshift(n % 4294967296, 13))
	return (n % 65521) / 65521
end

local function soft(a: number, b: number, v: number): number
	local t = min(max((v - a) / (b - a), 0), 1)
	return t * t * (3 - 2 * t)
end

function Stars.new(cfg: any): any
	return setmetatable({ cfg = cfg }, Stars)
end

-- how thick they live: rivers that wind, colonies, and real dark between
function Stars.thick(_self: any, x: number, z: number): number
	local u = x + 620 * sin(z / 1900 + 1.3) + 240 * sin(z / 610)
	local v = z + 560 * sin(x / 1700 + 0.4) + 210 * sin(x / 530 + 2)
	local river = 1 - soft(0.05, 0.42, abs(sin(u / 1500 + 0.5 * sin(v / 2300)) + 0.45 * sin(v / 1250 + 1.7)))
	local other = 1 - soft(0.02, 0.22, abs(sin(v / 2100 + 0.8 * sin(u / 2700)) - 0.5 * sin(u / 1650)))
	local colony = soft(0.55, 0.95, sin(u / 430 + 1.1) * sin(v / 510 + 0.2))
	local void = soft(-0.75, -0.25, sin(u / 2900 + 2.2) + 0.6 * sin(v / 2500))
	return min(1, max(river, other * 0.75, colony * 0.85) + 0.2) * (0.34 + 0.66 * void)
end

function Stars.around(self: any, x: number, z: number, most: number, rest: (() -> ())?): { Light }
	local S = self.cfg
	local out: { Light } = {}
	local C = S.Cell
	local n = math.ceil(S.Reach[1] / C)
	local ci, cj = floor(x / C), floor(z / C)
	for i = ci - n, ci + n do
		if rest then rest() end
		for j = cj - n, cj + n do
			local mx, mz = (i + 0.5) * C, (j + 0.5) * C
			local d = sqrt((mx - x) ^ 2 + (mz - z) ^ 2)
			if d > S.Reach[1] then continue end
			local thick = self:thick(mx, mz)
			local here = floor((if d < S.Reach[4] + C then 1 elseif d < S.Reach[3] + C then 0.45 elseif d < S.Reach[2] + C then 0.22 else 0.07) * thick * sqrt(thick) * S.PerCell + hash(i, j, 1))
			local most_ = max(thick * sqrt(thick) * S.PerCell, 1)
			for k = 1, here do
				-- the first of a cell may be great, the others are small and go out of sight sooner
				local great = k == 1 and hash(i, j, 2) < S.Great
				local far = if great or k <= 0.07 * most_ then S.Reach[1] elseif k <= 0.22 * most_ then S.Reach[2] elseif k <= 0.45 * most_ then S.Reach[3] else S.Reach[4]
				local px, pz = (i + hash(i, j, k * 7 + 3)) * C, (j + hash(i, j, k * 7 + 4)) * C
				local r = sqrt((px - x) ^ 2 + (pz - z) ^ 2)
				if r > far * 1.1 then continue end
				local u = hash(i, j, k * 7 + 5)
				local warm = hash(i, j, k * 7 + 6) < S.Warm
				table.insert(out, {
					id = 0, x = px, y = S.Height + 60 * sin(px / 210) * cos(pz / 260), z = pz,
					size = if great then S.Size[3] + (S.Size[4] - S.Size[3]) * u ^ 3 else S.Size[1] + (S.Size[2] - S.Size[1]) * u ^ 3,
					colour = if warm then S.WarmColour else S.Colours[1 + floor(hash(i, j, k * 7 + 7) ^ 2 * #S.Colours)],
					p = hash(i, j, k * 7 + 8) * TAU, w = S.Twinkle[1] + (S.Twinkle[2] - S.Twinkle[1]) * hash(i, j, k * 7 + 9) ^ 2,
					far = far, hang = 0, kind = if great then "great" else "small",
				})
			end
		end
	end
	-- curtains: threads that hang in rows from the roof, drops of light along each
	local T = S.Threads
	local tn = math.ceil(T.Reach / T.Every)
	local ti, tj = floor(x / T.Every), floor(z / T.Every)
	for i = ti - tn, ti + tn do
		for j = tj - tn, tj + tn do
			if hash(i, j, 901) > T.Chance then continue end
			local cx, cz = (i + 0.2 + 0.6 * hash(i, j, 902)) * T.Every, (j + 0.2 + 0.6 * hash(i, j, 903)) * T.Every
			if (cx - x) ^ 2 + (cz - z) ^ 2 > T.Reach ^ 2 then continue end
			local turn, bend = hash(i, j, 904) * TAU, (hash(i, j, 905) - 0.5) * 2.4
			local lx, lz = cx, cz
			local count = T.Rows[1] + floor(hash(i, j, 906) * (T.Rows[2] - T.Rows[1] + 1))
			for row = 1, count do
				local a = turn + bend * row / count
				local step = T.Apart * (0.25 + 1.9 * hash(i * 31 + row, j, 907) ^ 1.6)
				lx += cos(a) * step - sin(a) * T.Apart * 1.5 * (hash(i * 31 + row, j, 909) - 0.5)
				lz += sin(a) * step + cos(a) * T.Apart * 1.5 * (hash(i * 31 + row, j, 909) - 0.5)
				local long = T.Long[1] + (T.Long[2] - T.Long[1]) * (0.2 + 0.8 * sin(row / (count + 1) * math.pi)) * (0.12 + 0.88 * hash(i * 31 + row, j, 908) ^ 1.3)
				local drops = max(3, floor(long / T.Drop))
				for b = 1, drops do
					local down = long * (b / drops) ^ 0.65
					table.insert(out, {
						id = 0, x = lx, y = S.Height - down, z = lz, size = T.Size * (0.55 + 0.5 * hash(row, b, i) + (if b == drops then 0.9 else 0)),
						colour = S.Colours[1], p = turn * 3 + row * 0.7, w = b * 0.62, far = T.Reach, hang = down, kind = if b == drops then "end" else "thread",
					})
				end
			end
		end
	end
	local Q = S.Shape
	for ri = floor((x - 7000) / Q.Region), floor((x + 7000) / Q.Region) do
		for rj = floor((z - 7000) / Q.Region), floor((z + 7000) / Q.Region) do
			for i = 1, Q.Lights do
				local u = (i - 0.5) / Q.Lights
				local fin = i % 9 == 0
				local s = if fin then 0.2 + 0.16 * hash(i, 3, 81) else u ^ 1.15
				table.insert(out, {
					id = -(ri % 97) * 1e6 - (rj % 97) * 1e4 - i, x = (ri + 0.5) * Q.Region, y = -99999, z = (rj + 0.5) * Q.Region, size = 0, full = Q.Size * (1.5 - s) * (0.7 + 0.6 * hash(i, 5, 82)),
					colour = S.Colours[1 + i % 2], p = 0, w = 0, far = S.Reach[1], hang = 0, kind = "body",
					rx = (ri + 0.5) * Q.Region, rz = (rj + 0.5) * Q.Region, s = s, side = (if i % 2 == 0 then 1 else -1) * (if i % 4 < 2 then 0.97 else 0.6), fin = if fin then hash(i, 4, 83) ^ 0.5 else 0,
				})
			end
		end
	end
	for w, wall in S.Walls or {} do
		if (wall.x - x) ^ 2 + (wall.z - z) ^ 2 > wall.reach ^ 2 then continue end
		local rows = wall.rows
		for i = 1, #rows, 4 do
			local u = hash(i, w, 71)
			table.insert(out, {
				id = 0, x = wall.x + rows[i], y = wall.y + rows[i + 1], z = wall.z + rows[i + 2], size = rows[i + 3] / 10,
				colour = S.Colours[1 + floor(u * u * #S.Colours)], p = u * TAU, w = S.Twinkle[1] + (S.Twinkle[2] - S.Twinkle[1]) * hash(i, w, 72) ^ 2, far = wall.reach, hang = 0, kind = "wall",
			})
		end
	end
	-- biggest to the eye first: sixty shelves are enough, a true sort of thousands would be felt
	local shelves: { { Light } } = table.create(60)
	for i = 1, 60 do shelves[i] = {} end
	for _, l in out do
		if l.kind == "body" then table.insert(shelves[1], l) continue end -- they come first: there are few, and mostly none
		l.id = l.x * 8192 + l.z + l.hang / 1000 + (if l.kind == "wall" then l.y / 7 else 0)
		local seen = l.size / sqrt((l.x - x) ^ 2 + (l.z - z) ^ 2 + (if l.kind == "wall" then 90000 else 2073600))
		table.insert(shelves[min(max(floor(-math.log(seen) * 9) - 25, 1), 60)], l)
	end
	local list: { Light } = {}
	for _, shelf in shelves do
		for _, l in shelf do
			if #list < most then table.insert(list, l) end
		end
	end
	return list
end

-- the glow of all those too small to see: soft patches along the rivers
function Stars.patches(self: any, x: number, z: number): { { x: number, z: number, wide: number, thick: number } }
	local out = {}
	local C = self.cfg.Patch.Cell
	local n = math.ceil(self.cfg.Patch.Reach / C)
	for i = floor(x / C) - n, floor(x / C) + n do
		for j = floor(z / C) - n, floor(z / C) + n do
			local px, pz = (i + hash(i, j, 61)) * C, (j + hash(i, j, 62)) * C
			if (px - x) ^ 2 + (pz - z) ^ 2 > self.cfg.Patch.Reach ^ 2 then continue end
			local thick = self:thick(px, pz)
			if thick > 0.5 then table.insert(out, { x = px, z = pz, wide = C * (1.1 + 1.1 * hash(i, j, 63)), thick = thick }) end
		end
	end
	return out
end

-- something huge swims between the lights and us, every few minutes in each region; everybody sees the same one
function Stars.shape(self: any, x: number, z: number, now: number): (number?, number, number, number)
	local P = self.cfg.Shape
	local ri, rj = floor(x / P.Region), floor(z / P.Region)
	local clock = now + hash(ri, rj, 41) * P.Every
	local turn = floor(clock / P.Every)
	local age = clock - turn * P.Every
	local way = P.Region * 0.45 -- it stays inside its region, so no border ever cuts it
	if age * P.Speed > way then return nil, 0, 0, 0 end
	local a = hash(ri * 7 + turn % 9973, rj, 42) * TAU
	local dx, dz = cos(a), sin(a)
	local s = age * P.Speed - way / 2
	local side = (hash(ri * 7 + turn % 9973, rj, 43) - 0.5) * P.Region * 0.24
	local whole = soft(-0.5, -0.38, s / way) * (1 - soft(0.38, 0.5, s / way)) -- it sinks out of the roof and goes back into the dark
	return (ri + 0.5) * P.Region + dx * s - dz * side, (rj + 0.5) * P.Region + dz * s + dx * side, dx * whole, dz * whole
end

-- its width at share s of its length (without fins), and how far the swimming bends it aside there
local function girth(P: any, s: number): number
	return P.Wide * (min(1, sqrt(max(s, 0) * 7)) * max(1 - s, 0) ^ 0.7 + 0.05)
end
local function bend(P: any, s: number, t: number): number
	return P.Wide * 0.55 * sin(s * 5.2 - t * 0.55) * min(s + 0.15, 1)
end

-- the shape carries lights of its own, two rows along each side: here one of them is put where it is now. False while nothing passes
function Stars.place(self: any, l: any, now: number): boolean
	local P = self.cfg.Shape
	local t = now % 86400
	local px, pz, dx, dz = self:shape(l.rx, l.rz, t)
	local whole = sqrt(dx * dx + dz * dz)
	if not px or whole < 0.02 then l.y, l.whole, l.size = -99999, 0, 0 return false end
	dx, dz = dx / whole, dz / whole
	local aside = bend(P, l.s, t) + l.side * girth(P, l.s) * whole
	if l.fin > 0 then aside += l.side / abs(l.side) * P.Wide * 1.5 * (1 - abs(l.s - 0.28) / 0.08) * (0.7 + 0.3 * sin(t * 0.8)) * l.fin * whole end
	l.x, l.z = px - dx * l.s * P.Long - dz * aside, (pz :: number) - dz * l.s * P.Long + dx * aside
	l.y, l.whole, l.size = self.cfg.Height - 90, whole, l.full
	return true
end

function Stars.glow(self: any, l: Light, now: number): number
	local S = self.cfg
	local t = now % 86400
	local x, z = l.x, l.z
	local g: number
	if l.kind == "body" then
		local run = max(0, sin(t * 1.5 - (l :: any).s * 8)) -- light that runs from its head to its tail
		return ((l :: any).whole or 0) * (0.34 + 0.66 * run * run * run)
	end
	if l.hang > 0 then
		local run = sin(t * 1.1 - l.w + l.p * 0.35) -- light that runs down the thread
		g = 0.3 + 0.7 * max(0, run) ^ 3
	else
		local a, b = sin(t * l.w + l.p), sin(t * l.w * 0.37 + l.p * 2.1)
		local spark = max(0, a * b)
		spark = spark * spark * spark
		g = 0.42 + 0.2 * a + 0.62 * spark * spark
	end
	-- currents: two slow waves that cross, never straight
	local W = S.Waves
	local one = sin(TAU * ((x * 0.83 + z * 0.56) / W.Long - t * W.Speed / W.Long) + 1.4 * sin(z / 2300 + x / 4100))
	local two = sin(TAU * ((x * -0.41 + z * 0.91) / (W.Long * 1.7) - t * W.Speed * 0.7 / (W.Long * 1.7)) + 1.1 * sin(x / 1900))
	g += W.Strong * (max(0, one) ^ 5 + 0.7 * max(0, two) ^ 5) - 0.06
	-- a ring of light that runs out from one place
	local R = S.Rings
	local ri, rj = floor(x / R.Region), floor(z / R.Region)
	local clock = t + hash(ri, rj, 51) * R.Every
	local turn = floor(clock / R.Every)
	local age = clock - turn * R.Every
	if age < R.Lasts then
		local cx, cz = (ri + 0.3 + 0.4 * hash(ri, rj * 3 + turn % 9973, 52)) * R.Region, (rj + 0.3 + 0.4 * hash(ri, rj * 3 + turn % 9973, 53)) * R.Region
		local d = (sqrt((x - cx) ^ 2 + (z - cz) ^ 2) - age * R.Speed) / R.Wide
		if d < 3 and d > -6 then g += R.Strong * (1 - age / R.Lasts) * (if d > 0 then exp(-d * d * 3) else exp(-d * d * 0.35)) end
	end
	-- the shape: lights go out before it and come back behind it, brighter for a while
	if l.kind == "wall" then return min(max(g, 0), 1) end
	local P = S.Shape
	local px, pz, dx, dz = self:shape(x, z, t)
	if px then
		local whole = max(sqrt(dx * dx + dz * dz), 0.001)
		dx, dz = dx / whole, dz / whole
		local along, aside = (x - px) * dx + (z - pz :: number) * dz, -(x - px) * dz + (z - pz) * dx
		local s = -along / P.Long -- 0 at the head, 1 at the end of the tail
		if s > -0.1 and s < 1.6 then
			local body = aside - bend(P, s, t)
			local half = if s < 0 or s > 1 then 0 else girth(P, s)
			if s > 0.2 and s < 0.36 then half += P.Wide * 1.5 * (1 - abs(s - 0.28) / 0.08) * (0.7 + 0.3 * sin(t * 0.8)) end -- its fins
			half *= whole
			local off = abs(body)
			-- they flare up where it pushes the water of the dark aside, and go out where it is
			if half > 20 then g += P.Rim * exp(-((off - half * 1.25) / (half * 0.28 + 40)) ^ 2) end
			g *= soft(half * 0.88, half * 1.06 + 10, off)
			if s > 0.7 then g += 0.5 * (1 - soft(0, P.Wide * 1.6, abs(body))) * (1 - soft(0.9, 1.6, s)) * soft(0.7, 1, s) end
		end
	end
	return min(max(g, 0), 1)
end

return Stars
