--!strict
--!native
--!optimize 2
-- Purpose: a window of the sea round something that moves in it, finer than the sea itself: water raised there runs off as waves, foam drifts, spreads and opens into lace. Its cells stand still in the world, the window moves over them. Plain numbers, no instances.
-- Dependencies: none. Every place is a REST place (where that bit of water lies when no wave moves it), so the foam rides the swell.
-- Public: new(cells, dots, studs, size) -> window; :move(x, z); :raise(x, z, radius, height, share), :shove(x, z, radius, vx, vz, share), :land(x, z, radius, strength, vx, vz), :froth(x, z, radius, much); :step(dt); :rise(x, z) -> studs higher, foam 0..1; :paint(out, tone) fills the foam's picture (dots by dots, laid over `studs`, corner at 0, 0, repeating).

local clamp, max, min, sin, floor, sqrt, exp, abs = math.clamp, math.max, math.min, math.sin, math.floor, math.sqrt, math.exp, math.abs
local readf32, writef32, readu8, writeu8, writeu32 = buffer.readf32, buffer.writef32, buffer.readu8, buffer.writeu8, buffer.writeu32

-- For something of 100 studs. Lengths grow with size, times and speeds with its square root.
local C = {
	Speed = 19, Calm = 0.75, Cap = 6, -- raised water runs off this fast, calms down, stands this high at most
	Breaks = 0.42, White = 1.6, -- where it is steeper than this it breaks and turns white, how fast
	Lasts = 9, Spread = 1.1, Thick = 1.25, Still = 0.8, -- foam: seconds, how it spreads, how thick at most, how soon its drift ends
	Blow = 0.3, -- how hard water that comes down dents the sea
	Airy = 0.55, -- how much air shows in the water between the foam
	Tile = 256, LaceStuds = 96, -- the lace: dots, and studs it covers before it repeats
}

local WashWindow = {}
WashWindow.__index = WashWindow

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Noise that repeats after `wrap` steps both ways.
local function hash(x: number, y: number, q: number): number
	local a = sin(x * 127.1 + y * 311.7 + q * 74.7) * 43758.5453
	return a - floor(a)
end
local function grain(x: number, y: number, wx: number, wy: number, q: number): number
	local X, Y = floor(x), floor(y)
	local f, e = x - X, y - Y
	local u, v = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
	local a, b = hash(X % wx, Y % wy, q), hash((X + 1) % wx, Y % wy, q)
	local c, d = hash(X % wx, (Y + 1) % wy, q), hash((X + 1) % wx, (Y + 1) % wy, q)
	return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
end

-- Turns a field into shares: 0.3 then means that three tenths of the picture lie lower. So `torn by 0.3` tears three tenths away.
local function even(field: { number }): buffer
	local n = #field
	local order = table.create(n, 0)
	for i = 1, n do
		order[i] = i
	end
	table.sort(order, function(a, b)
		return field[a] < field[b]
	end)
	local out = buffer.create(n)
	for rank, i in order do
		writeu8(out, i - 1, floor((rank - 1) / n * 255.99))
	end
	return out
end

-- How foam opens: closed when thick, then round holes, at last a lace of thin lines.
local function lacing(size: number): (buffer, buffer)
	local field, up = table.create(size * size, 0), table.create(size * size, 0)
	local function cells(u: number, v: number, many: number, q: number): number -- 1 on the border between two bubbles, 0 in the middle of one
		local x, y = u * many, v * many
		local X, Y = floor(x), floor(y)
		local one, two = 9, 9
		for j = -1, 1 do
			for i = -1, 1 do
				local a, b = (X + i) % many, (Y + j) % many
				local dx, dy = X + i + 0.15 + 0.7 * hash(a, b, q) - x, Y + j + 0.15 + 0.7 * hash(a, b, q + 1) - y
				local d = sqrt(dx * dx + dy * dy)
				if d < one then
					one, two = d, one
				elseif d < two then
					two = d
				end
			end
		end
		return 1 - clamp((two - one) * 1.6, 0, 1)
	end
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu = u + 0.020 * (grain(u * 12, v * 12, 12, 12, 11) - 0.5) + 0.008 * (grain(u * 40, v * 40, 40, 40, 12) - 0.5)
			local bv = v + 0.020 * (grain(u * 12, v * 12, 12, 12, 13) - 0.5) + 0.008 * (grain(u * 40, v * 40, 40, 40, 14) - 0.5)
			local patch = grain(bu * 7, bv * 7, 7, 7, 15) * 0.6 + grain(bu * 17, bv * 17, 17, 17, 16) * 0.4
			local big, small = cells(bu, bv, 15, 17), cells(bu, bv, 41, 19)
			field[y * size + x + 1] = 0.62 * patch + 0.34 * big + 0.24 * small + 0.10 * grain(bu * 96, bv * 96, 96, 96, 21)
			up[y * size + x + 1] = 0.5 * grain(bu * 22, bv * 22, 22, 22, 23) + 0.32 * grain(bu * 56, bv * 56, 56, 56, 24) + 0.22 * grain(bu * 128, bv * 128, 128, 128, 25)
		end
	end
	-- lit from one side, so thick foam shows its lumps
	local light = buffer.create(size * size)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local a, b = up[y * size + (x + 1) % size + 1], up[y * size + (x - 1) % size + 1]
			local c, d = up[(y + 1) % size * size + x + 1], up[(y - 1) % size * size + x + 1]
			writeu8(light, y * size + x, floor(255 * clamp(0.62 + 2.1 * ((a - b) * 0.8 + (c - d) * 0.6) + 0.5 * (up[y * size + x + 1] - 0.52), 0, 1)))
		end
	end
	return even(field), light
end

local lace: buffer?, lumps: buffer?
local TILE = C.Tile

function WashWindow.new(cells: number, dots: number, studs: number, size: number)
	if not lace then
		lace, lumps = lacing(TILE)
	end
	local function field(): buffer
		return buffer.create(cells * cells * 4)
	end
	return setmetatable({
		N = cells, D = studs / cells, S = dots, studs = studs, size = size / 100, slow = sqrt(size / 100), ix = nil :: number?, iz = 0,
		H = field(), V = field(), F = field(), U = field(), W = field(), T = field(), -- height, its speed, foam, its drift, and a spare
	}, WashWindow)
end

-- Studs the sea stands higher at a rest place, and its foam (0..1+).
function WashWindow.rise(self: any, x: number, z: number): (number, number)
	local N, D = self.N, self.D
	if not self.ix then
		return 0, 0
	end
	local a, b = x / D - 0.5, z / D - 0.5
	local X, Z = floor(a), floor(b)
	local half = N / 2
	if X < self.ix - half + 1 or X > self.ix + half - 3 or Z < self.iz - half + 1 or Z > self.iz + half - 3 then
		return 0, 0
	end
	local u, v = a - X, b - Z
	local x0, x1, z0, z1 = X % N, (X + 1) % N, Z % N * N, (Z + 1) % N * N
	local i, j, k, l = (z0 + x0) * 4, (z0 + x1) * 4, (z1 + x0) * 4, (z1 + x1) * 4
	local H, F = self.H, self.F
	local p, q, r, s = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
	local foam = readf32(F, i) * p + readf32(F, j) * q + readf32(F, k) * r + readf32(F, l) * s
	-- the height is rounded over nine cells: a crest that kinks at every cell would show as teeth against the sea behind it
	local mx, mz = floor(a + 0.5), floor(b + 0.5)
	local e, f = a - mx, b - mz
	local w0, w1, w2 = 0.5 * (0.5 - e) ^ 2, 0.75 - e * e, 0.5 * (0.5 + e) ^ 2
	local c0, c1, c2 = (mx - 1) % N, mx % N, (mx + 1) % N
	local function line(o: number): number
		local at = o % N * N
		return readf32(H, (at + c0) * 4) * w0 + readf32(H, (at + c1) * 4) * w1 + readf32(H, (at + c2) * 4) * w2
	end
	return line(mz - 1) * 0.5 * (0.5 - f) ^ 2 + line(mz) * (0.75 - f * f) + line(mz + 1) * 0.5 * (0.5 + f) ^ 2, foam
end

-- Puts the window's middle over a rest place; what comes in at its edge is calm sea.
function WashWindow.move(self: any, x: number, z: number)
	local N, D = self.N, self.D
	local X, Z = floor(x / D), floor(z / D)
	local all = { self.H, self.V, self.F, self.U, self.W }
	if not self.ix or abs(X - self.ix) >= N / 2 or abs(Z - self.iz) >= N / 2 then
		for _, b in all do
			buffer.fill(b, 0, 0)
		end
	else
		local half = N / 2
		for new = min(self.ix, X) + half, max(self.ix, X) + half - 1 do
			for j = 0, N - 1 do
				for _, b in all do
					writef32(b, (j * N + new % N) * 4, 0)
				end
			end
		end
		for new = min(self.iz, Z) + half, max(self.iz, Z) + half - 1 do
			for _, b in all do
				buffer.fill(b, new % N * N * 4, 0, N * 4)
			end
		end
	end
	self.ix, self.iz = X, Z
end

-- Calls f(offset, weight 0..1) for the cells within r studs of a rest place.
local function round(self: any, x: number, z: number, r: number, f: (number, number) -> ())
	local N, D = self.N, self.D
	local half = N / 2 - 2
	for Z = max(floor((z - r) / D), self.iz - half), min(floor((z + r) / D), self.iz + half) do
		for X = max(floor((x - r) / D), self.ix - half), min(floor((x + r) / D), self.ix + half) do
			local dx, dz = ((X + 0.5) * D - x) / r, ((Z + 0.5) * D - z) / r
			local d = 1 - dx * dx - dz * dz
			if d > 0 then
				f((Z % N * N + X % N) * 4, d * d)
			end
		end
	end
end

-- The sea is pushed up: towards `height` in the middle, `share` (0..1) of the way now.
function WashWindow.raise(self: any, x: number, z: number, r: number, height: number, share: number)
	local H, V = self.H, self.V
	round(self, x, z, r, function(o, w)
		local h = readf32(H, o)
		if h < height * w then
			writef32(H, o, h + (height * w - h) * share)
			writef32(V, o, readf32(V, o) * 0.9)
		end
	end)
end

-- Foam there is carried off that way.
function WashWindow.shove(self: any, x: number, z: number, r: number, vx: number, vz: number, share: number)
	local U, W = self.U, self.W
	round(self, x, z, r, function(o, w)
		local a, b = readf32(U, o), readf32(W, o)
		writef32(U, o, a + (vx - a) * w * share)
		writef32(W, o, b + (vz - b) * w * share)
	end)
end

function WashWindow.froth(self: any, x: number, z: number, r: number, much: number)
	local F = self.F
	round(self, x, z, r, function(o, w)
		writef32(F, o, min(readf32(F, o) + w * much, C.Thick))
	end)
end

-- Water comes down: it dents the sea, leaves foam and drags it along.
function WashWindow.land(self: any, x: number, z: number, r: number, strength: number, vx: number, vz: number)
	local V, blow = self.V, strength * C.Blow * self.slow
	self:froth(x, z, r, strength)
	self:shove(x, z, r, vx, vz, 0.25)
	round(self, x, z, r, function(o, w)
		writef32(V, o, readf32(V, o) - w * blow)
	end)
end

-- Raised water runs off as waves, foam drifts, spreads and thins.
function WashWindow.step(self: any, dt: number)
	local N, D = self.N, self.D
	local H, V, F, U, W, T = self.H, self.V, self.F, self.U, self.W, self.T
	local mask = N - 1
	local slow = self.slow
	local pull, calm, still = C.Speed * C.Speed * self.size / (D * D) * dt, exp(-C.Calm * dt / slow), exp(-C.Still * dt / slow)
	local fade, spread = dt / (C.Lasts * slow), C.Spread * slow * self.size * dt / (D * D)
	local breaks, tall = C.Breaks * D * 2, C.Cap * self.size
	for j = 0, N - 1 do
		local r, up, dn = j * N, bit32.band(j - 1, mask) * N, bit32.band(j + 1, mask) * N
		for i = 0, N - 1 do
			local c = (r + i) * 4
			local e, w = (r + bit32.band(i + 1, mask)) * 4, (r + bit32.band(i - 1, mask)) * 4
			local n, s = (up + i) * 4, (dn + i) * 4
			local h = readf32(H, c)
			local he, hw, hn, hs = readf32(H, e), readf32(H, w), readf32(H, n), readf32(H, s)
			writef32(V, c, (readf32(V, c) + (he + hw + hn + hs - 4 * h) * pull) * calm)
			-- foam: carried along with the water that was thrown sideways
			local ux, uz = readf32(U, c), readf32(W, c)
			local f = readf32(F, c)
			local fe, fw, fn, fs = readf32(F, e), readf32(F, w), readf32(F, n), readf32(F, s)
			if ux ~= 0 or uz ~= 0 or f > 0 or fe + fw + fn + fs > 0 then
				local g = f + (fe + fw + fn + fs - 4 * f) * spread
				g -= dt / D * ((ux > 0 and ux * (f - fw) or ux * (fe - f)) + (uz > 0 and uz * (f - fn) or uz * (fs - f)))
				-- a steep raised edge breaks and turns white
				local steep = max(abs(he - hw), abs(hs - hn))
				if steep > breaks then
					g += min((steep - breaks) * C.White, 5) * dt
				end
				g -= fade * (0.35 + 0.65 * min(g, 1))
				writef32(T, c, g > 0 and min(g, C.Thick) or 0)
				writef32(U, c, abs(ux) > 0.05 and ux * still or 0)
				writef32(W, c, abs(uz) > 0.05 and uz * still or 0)
			else
				writef32(T, c, 0)
			end
		end
	end
	for c = 0, N * N * 4 - 4, 4 do
		writef32(H, c, clamp(readf32(H, c) + readf32(V, c) * dt, -tall * 0.25, tall))
	end
	self.F, self.T = T, F
end

-- The foam on the sea: white lumps, and between them water still full of air in the tone given (r, g, b in 0..1). S by S, laid over the window, its corner at rest place 0, 0 and repeating.
function WashWindow.paint(self: any, out: buffer, tone: { number }, part: number?, parts: number?)
	local S, N = self.S, self.N
	local F = self.F
	local k = S / N -- texels per cell
	local holes, light = lace :: buffer, lumps :: buffer
	local clear = floor(255 * tone[1]) + floor(255 * tone[2]) * 256 + floor(255 * tone[3]) * 65536 -- nothing there, but in the water's colour, or the foam would get grey edges
	local step = floor(self.studs / S * TILE / C.LaceStuds + 0.5)
	local many = N / (parts or 1) -- one part of it at a time, if asked
	for j = ((part or 1) - 1) * many, (part or 1) * many - 1 do
		local r0, r1 = j * N, (j + 1) % N * N
		for i = 0, N - 1 do
			local i1 = (i + 1) % N
			local a, b, c, d = readf32(F, (r0 + i) * 4), readf32(F, (r0 + i1) * 4), readf32(F, (r1 + i) * 4), readf32(F, (r1 + i1) * 4)
			local none = max(a, b, c, d) < 0.02
			for y = 0, k - 1 do
				-- cell middles carry the numbers: the picture is laid half a cell on
				local Y = (j * k + y + k // 2) % S
				local v = (y + 0.5) / k
				local l, m = a + (c - a) * v, b + (d - b) * v
				local row = (Y * step) % TILE * TILE
				for x = 0, k - 1 do
					local X = (i * k + x + k // 2) % S
					local o = (Y * S + X) * 4
					if none then
						writeu32(out, o, clear)
					else
						local f = l + (m - l) * (x + 0.5) / k
						local p = row + (X * step) % TILE
						local open = readu8(holes, p) / 255
						local solid = clamp((open - 1 + f * 0.92) * (4 + 5 * f), 0, 1) * clamp(f * 3.2, 0, 1)
						local lit = readu8(light, p) / 255
						local bright = 1 - (1 - lit) * (0.25 + 0.35 * clamp(f, 0, 1))
						local air = smooth(f * 1.15) * C.Airy * (0.7 + 0.5 * open)
						local a = solid + (1 - solid) * air
						local k1 = solid / max(a, 0.01)
						local k2 = 1 - k1
						writeu32(out, o, floor(255 * (bright * k1 + tone[1] * k2)) + floor(255 * (bright * k1 + tone[2] * k2)) * 256 + floor(255 * (bright * k1 + tone[3] * k2)) * 65536 + floor(255 * min(a, 1)) * 0x1000000)
					end
				end
			end
		end
	end
end

return WashWindow
