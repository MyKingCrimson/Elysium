--!strict
--!native
--!optimize 2
-- Purpose: the wave a hull throws aside, as one unbroken skin of water. The sea ahead of her is cut into upright slices that stand still in the world; her planks push the water of every slice up and outwards, it rises as a smooth swell, leans over, thins at its lip, falls on its own arc and strikes the sea. Plain numbers, no instances.
-- Dependencies: none. Lengths grow with size (1 = something of 100 studs), times and speeds with its square root.
-- Public: new(slices, points, gap, size) -> wave (one side of a hull); :birth(x, z, outX, outZ); :step(dt, sea, touch, struck) with sea(x, z) -> height, touch(x, z, slice) -> how far out the plank stands (nil: she is past or out of the water), push in studs/s, struck(x, z, vx, vz, blow) and fly(x, y, z, vx, vy, vz, white) for bits of a breaking lip; :lay() fills .x .y .z .nx .ny .nz .white (0 clear, 1 broken) .much (0 on the sea, 1 high over it) .u .v .rim (studs from its outer edge, for a hull of 100) .age (0 whole, 1 torn, more: the last of it goes) of .faces; .live slices are in use; :dots(k) and :paint(out, k, tone) make its picture for the game.

local clamp, max, min, floor, sqrt, exp, noise = math.clamp, math.max, math.min, math.floor, math.sqrt, math.exp, math.noise

local C = {
	Fall = 31, -- studs/s2
	Near = 0.55, Grows = 1.1, More = 6, -- studs between the first two bits of a slice, each next one so many times farther; corners more than bits
	Reach = 3.4, Quick = 22, -- how far into the water her push is felt; how soon the water follows it
	Up = 0.95, Out = 0.62, Lets = 10, Hard = { 18, 12 }, Wide = 0.5, Tall = 0.35, Beaten = 0.55, Heavier = { 0.8, 1.2 }, -- the way it is thrown; so high over the sea it is free of her; a push harder than the first throws it as much higher for every so many studs/s more, wider and taller, and beats it white; how much sooner a heavy hull's water falls and tears
	Clings = 3, Sides = 7, -- how strongly water keeps up with the water next to it, across and along
	Drag = 0.12, Rest = 2.6, -- of the air; how soon water that lies on the sea again loses its way
	Hits = 5, Back = 0.2, Keeps = 0.45, -- falling faster than this it splashes; the share it bounces, the share of its way it keeps
	Thin = { 2.2, 4.6 }, -- drawn out so many times its length it begins to whiten, and is torn
	Feeds = 1, -- so far from the planks the last bit may be before fresh water comes in behind it
	Under = 0.35, -- where it lies flat it is drawn so far under the sea, which has it back
	Breaks = 3, Churned = 0.42, Lasts = 1.3, -- how fast a lip turns white, how white water leaves the planks, seconds until it has cleared again
	Rim = 4.5, -- studs of its outer edge
	Whole = 0.1, Torn = 0.9, Goes = 0.7, -- seconds it stays whole once it stands, seconds until it is torn through, how fast what is left of a broad one goes after that
	Body = 0.86, -- how much whole water hides
	Evens = 3, EvensHeavy = 5, -- times the slices are evened out against each other, and so many more for a heavy hull
	Leans = 0.22, -- a side she leans onto throws lower and wider
	Tongues = 0.45, -- the outermost water of neighbouring slices flies so differently
	Ripples = 0.26, -- no wave is even
	Green = { 2, 5 }, -- studs over the sea where a heavy hull's throw begins to be white, and how many more until it is
	Front = { 7, 1.5 }, -- so many slices at the front of a great sheet are torn, and how far
	Holes = 0.4, -- share of a great sheet that stays whole
	Bays = 16, -- how deep it is torn in from its edge
	Fans = 1.6, -- a great throw goes out as one broad fan, not in spikes
}

local BowWave = {}
BowWave.__index = BowWave

export type Sea = (number, number) -> number
export type Touch = (number, number, number) -> (number?, number, number)
export type Struck = (number, number, number, number, number) -> ()

export type Fly = (number, number, number, number, number, number, number) -> ()

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function BowWave.new(slices: number, points: number, gap: number, size: number)
	local wide = points + 1 + C.More
	local faces, corners = {}, slices * wide
	for r = 0, slices - 2 do
		for i = 1, wide - 1 do
			local a = r * wide + i
			table.insert(faces, { a, a + 1, a + wide })
			table.insert(faces, { a + 1, a + wide + 1, a + wide })
		end
	end
	local first, len = table.create(points, 0), table.create(points, 0)
	local e = C.Near * size * 0.5
	for i = 1, points do
		first[i] = e
		len[i] = C.Near * size * C.Grows ^ (i - 1)
		e += len[i]
	end
	local many = slices * points
	local function zeros(n: number): { number }
		return table.create(n, 0)
	end
	return setmetatable({
		slices = slices, points = points, gap = gap, size = size, slow = sqrt(size), first = first, last = len, len = zeros(many), vv = zeros(many), pe = {}, ph = {}, pb = {}, pv = {}, pw = {}, fo = zeros(many), run = {}, faces = faces, corners = corners,
		x = zeros(corners), y = zeros(corners), z = zeros(corners), nx = zeros(corners), ny = table.create(corners, 1), nz = zeros(corners), white = zeros(corners), much = zeros(corners), rim = zeros(corners), age = zeros(corners), u = zeros(corners), v = zeros(corners),
		-- every slice: where it stands, which way is out, where the plank is; every bit in it: how far out, how high over the sea, its speeds
		ox = zeros(slices), oz = zeros(slices), dx = zeros(slices), dz = zeros(slices), at = zeros(slices), hold = table.create(slices, false), base = zeros(many),
		e = zeros(many), h = zeros(many), ve = zeros(many), vh = zeros(many), high = zeros(slices),
		seed = 0, low = 0, heavy = 0, -- heavy: over 0 for a hull whose blows count for more
		 newest = 0, born = 0, live = 0,
	}, BowWave)
end

-- Fresh water at the planks: every bit moves one place outwards, the one that is needed least makes room.
local function feed(self: any, row: number, plank: number)
	local n = self.points
	local E, H, VE, VH, B, L, V, F = self.e, self.h, self.ve, self.vh, self.base, self.len, self.vv, self.fo
	local least, spare = math.huge, 2
	for i = 2, n - 1 do
		local o = row + i
		local a, b, c, d = E[o] - E[o - 1], H[o] - H[o - 1], E[o + 1] - E[o], H[o + 1] - H[o]
		local worth = sqrt(a * a + b * b) + sqrt(c * c + d * d)
		if H[o] <= 0 and H[o - 1] <= 0 and H[o + 1] <= 0 then
			worth *= 0.3 -- flat sea needs few
		end
		if worth < least then
			least, spare = worth, i
		end
	end
	local q = row + spare
	L[q - 1] += L[q]
	for o = q, row + 2, -1 do
		E[o], H[o], VE[o], VH[o], B[o], L[o], V[o], F[o] = E[o - 1], H[o - 1], VE[o - 1], VH[o - 1], B[o - 1], L[o - 1], V[o - 1], F[o - 1]
	end
	local o = row + 1
	local gap = max(E[o] - plank, 0.1)
	E[o], H[o], VE[o], VH[o], L[o], V[o], F[o] = plank, 0, 0, 0, gap, V[o] - gap, C.Churned
end

-- A new slice where her stem cuts in now.
function BowWave.birth(self: any, x: number, z: number, outX: number, outZ: number)
	self.newest = self.newest % self.slices + 1
	self.born += 1
	self.live = min(self.live + 1, self.slices)
	local s, n = self.newest, self.points
	self.ox[s], self.oz[s], self.dx[s], self.dz[s], self.at[s], self.high[s], self.hold[s] = x, z, outX, outZ, 0, 0, true
	for i = 1, n do
		local o = (s - 1) * n + i
		self.e[o], self.h[o], self.ve[o], self.vh[o], self.base[o], self.len[o], self.vv[o], self.fo[o] = self.first[i], 0, 0, 0, 0, self.last[i], self.first[i], 0
	end
end

-- What the two slices beside it do at the same water: the bit there that left the planks when this one did.
local function beside(A: { number }, V: { number }, row: number, n: number, v: number, i: number): number
	while i > 1 and V[row + i] > v do
		i -= 1
	end
	while i < n - 1 and V[row + i + 1] < v do
		i += 1
	end
	i = min(i, n - 1)
	local a, b = V[row + i], V[row + i + 1]
	return A[row + i] + (A[row + i + 1] - A[row + i]) * clamp((v - a) / max(b - a, 1e-3), 0, 1)
end

local function across(A: { number }, V: { number }, prev: number, next_: number, n: number, v: number, i: number): number
	return (beside(A, V, prev, n, v, i) + beside(A, V, next_, n, v, i)) * 0.5
end

function BowWave.step(self: any, dt: number, sea: Sea, touch: Touch, struck: Struck?, fly: Fly?)
	local n, slow, size = self.points, self.slow, self.size
	local E, H, VE, VH, VV, F, L = self.e, self.h, self.ve, self.vh, self.vv, self.fo, self.len
	local fade = exp(-dt / (C.Lasts * slow))
	local reach, lets = C.Reach * size, C.Lets * size
	local low, dense = self.low, min(self.heavy * 1.6, 1)
	local fall, tears = C.Fall * (1 + C.Heavier[1] * self.heavy), 1 + C.Heavier[2] * self.heavy
	local cling, sides = min(C.Clings / slow * dt, 0.4), min(C.Sides / slow * dt, 0.4)
	local air, rest = exp(-C.Drag / slow * dt), exp(-C.Rest / slow * dt)
	for back = 0, self.live - 1 do
		local s = (self.newest - 1 - back) % self.slices + 1
		local row = (s - 1) * n
		local ox, oz, dx, dz = self.ox[s], self.oz[s], self.dx[s], self.dz[s]
		local plank, push, way = nil, 0, 0
		if self.hold[s] then
			plank, push, way = touch(ox, oz, s)
			if way >= 1 then
				self.hold[s] = false -- she has gone by
			end
		end
		local moved, top = 0, 0
		if plank and E[row + 1] - max(plank, self.at[s]) > C.Feeds * size then
			feed(self, row, max(plank, self.at[s]))
		end
		if plank then
			moved = clamp((plank - self.at[s]) / dt, 0, 30 * slow)
			self.at[s] = plank
		end
		-- the slice next to it, one born before and one after
		local prev = back < self.live - 1 and ((s - 2) % self.slices) * n or row
		local next_ = back > 0 and (s % self.slices) * n or row
		local hard = max(push / slow - C.Hard[1], 0) / C.Hard[2] * self.heavy
		local whole = 1 / (1 + C.Fans * min(hard, 1.5))
		local wild = 1 + whole * C.Ripples * (noise((self.born - back) * self.gap / size * 0.12, 3.7, 0) * 2 + noise((self.born - back) * self.gap / size * 0.31, 9.1, 0))
		push *= wild
		local lets, wide = lets * (1 + hard), C.Out + C.Wide * min(hard, 1.5)
		local tall, beaten = C.Up + C.Tall * min(hard, 1.5), C.Beaten * min(hard, 1.5)
		local tongue = noise((self.born - back) * self.gap / size * 0.21, 41.3, self.seed) * 1.6 + noise((self.born - back) * self.gap / size * 0.55, 77.1, self.seed) * 0.9
		for i = 1, n do
			local o = row + i
			local e, h, ve, vh = E[o], H[o], VE[o], VH[o]
			-- water keeps up with the water beside it, or it would fly as dust and not as a wave
			local l, r = i > 1 and o - 1 or o, i < n and o + 1 or o
			if h > 0.05 or VH[l] > 1 or VH[prev + i] > 1 or VH[next_ + i] > 1 then
				ve += ((VE[l] + VE[r]) * 0.5 - ve) * cling + (across(VE, VV, prev, next_, n, VV[o], i) - ve) * sides
				vh += ((VH[l] + VH[r]) * 0.5 - vh) * cling + (across(VH, VV, prev, next_, n, VV[o], i) - vh) * sides
			end
			if plank then
				local d = e - plank
				if d < 0 then
					e, d = plank, 0
					ve = max(ve, moved)
				end
				if push > 0 and h < lets then
					local felt = exp(-d / reach) * (1 - h / lets)
					local k = min(C.Quick / slow * dt, 1)
					local up, out = push * tall * (1 - C.Leans * low) * felt, max(push * wide * (1 + 1.6 * C.Leans * low), moved) * felt
					-- the first water out, which becomes the lip, goes in tongues
					local t = 1 + whole * C.Tongues * tongue * smooth((VV[o] + 2 * size) / (3 * size))
					up, out = up * t, out * t
					if beaten > 0 and felt > 0.2 then
						F[o] = max(F[o], min(beaten * wild * (0.6 + 0.8 * t * felt), 0.95))
					end
					if vh < up then
						vh += (up - vh) * k
					end
					if ve < out then
						ve += (out - ve) * k
					end
				end
			end
			if h > 0 or vh > 0 then
				vh = vh * air - fall * dt
				h += vh * dt
				ve *= air
				if h <= 0 then
					if vh < -C.Hits * slow and struck then
						local out = e
						struck(ox + dx * out, oz + dz * out, dx * ve, dz * ve, -vh / slow)
						F[o] = max(F[o], 0.8)
					end
					h, vh, ve = 0, vh < -2 * slow and -vh * C.Back or 0, ve * C.Keeps
				end
			else
				ve *= rest
			end
			e += ve * dt
			-- it breaks where it leans over and where it is drawn thin, and stays white a while wherever it goes
			local f = F[o] * fade
			if h > 0.6 * size and i < n then
				local de, dh = E[o + 1] - e, H[o + 1] - h
				local over = smooth((0.35 * L[o] - de) / L[o]) * smooth(h / (3 * size))
				local thin = smooth((sqrt(de * de + dh * dh) / L[o] - C.Thin[1]) / (C.Thin[2] - C.Thin[1]))
				f = min(f + max(over, thin * 0.7) * C.Breaks / slow * dt, 1)
				if fly and dense > 0 then -- a heavy throw frays all along its outer edge, from the moment it rises
					local edge = i / n
					if h > 4 * size and edge > 0.4 then
						fly(ox + dx * e, self.base[o] + h, oz + dz * e, dx * ve, vh, dz * ve, edge * edge * dense)
					end
				elseif fly and f > 0.55 and vh < 3 * slow then
					fly(ox + dx * e, self.base[o] + h, oz + dz * e, dx * ve, vh, dz * ve, f)
				end
			end
			F[o] = f
			E[o], H[o], VE[o], VH[o] = e, h, ve, vh
			top = max(top, h)
		end
		-- the water under it: the sea at three places, a curve between
		local far = E[row + n]
		local a, b, c = sea(ox, oz), sea(ox + dx * far * 0.5, oz + dz * far * 0.5), sea(ox + dx * far, oz + dz * far)
		for i = 1, n do
			local t = E[row + i] / far
			self.base[row + i] = a * (1 - t) * (1 - 2 * t) + 4 * b * t * (1 - t) + c * t * (2 * t - 1)
		end
		if top > 1.6 * size or self.high[s] > 0 then
			self.high[s] += dt * tears -- since it stood up; the longer in the air, the more it is torn
		end
	end
end

function BowWave.lay(self: any)
	local n, w, slices = self.points, self.points + 1 + C.More, self.slices
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local RIM, AGE = self.rim, self.age
	local dense = min(self.heavy * 1.6, 1)
	local E, H, base = self.e, self.h, self.base
	local VV, size = self.vv, self.size
	local PE, PH, PB, PV, PW, run = self.pe, self.ph, self.pb, self.pv, self.pw, self.run
	for r = 0, slices - 1 do
		local back = min(r, max(self.live - 1, 0))
		local s = (self.newest - 1 - back) % slices + 1
		local row = (s - 1) * n
		local ox, oz, dx, dz = self.ox[s], self.oz[s], self.dx[s], self.dz[s]
		local old = smooth((self.live - 1 - back) / 4) -- the last ones melt into the sea
		-- the slice's line from the plank outwards; corners are dealt out along it evenly, more where it stands high
		PE[1], PH[1], PB[1], PV[1], PW[1], run[1] = min(self.at[s] - 0.4, E[row + 1]), 0, base[row + 1], VV[row + 1] - 0.5, 0, 0
		for i = 1, n do
			local o = row + i
			local h = H[o] * old
			PE[i + 1], PH[i + 1], PB[i + 1], PV[i + 1] = E[o], h, base[o], VV[o]
			local de, dh = E[o] - PE[i], h - PH[i]
			local long = sqrt(de * de + dh * dh)
			PW[i + 1] = self.fo[o] * old
			run[i + 1] = run[i] + long * (0.25 + 0.75 * smooth((h + PH[i]) / size)) + 1e-4
		end
		-- how far it leans out over its own foot: there is the rim, which goes white and tears first
		local most, foot = 0, nil
		for i = 2, n + 1 do
			if PH[i] > 0.8 * size then
				most, foot = max(most, PE[i]), nil
			elseif not foot then
				foot = PE[i]
			end
		end
		local stood = (self.high[s] / self.slow - C.Whole) / C.Torn
		local age = smooth(stood) + max(stood - 1, 0) * C.Torn * C.Goes
		if dense > 0 and r < C.Front[1] then -- its foremost edge is torn from the first moment, or a tall sheet would stand there like a wall
			local top = 0
			for i = 2, n + 1 do
				top = max(top, PH[i])
			end
			age = max(age, C.Front[2] * dense * (1 - r / C.Front[1]) * smooth((top / size - 5) / 8))
		end
		local lip = foot and smooth((most - foot - size) / (C.Rim * size)) or 0
		local k, all = 1, run[n + 1]
		for i = 1, w do
			local c = r * w + i
			local want = all * (i - 1) / (w - 1)
			while k < n and run[k + 1] < want do
				k += 1
			end
			local t = clamp((want - run[k]) / (run[k + 1] - run[k]), 0, 1)
			local e, h = PE[k] + (PE[k + 1] - PE[k]) * t, PH[k] + (PH[k + 1] - PH[k]) * t
			X[c], Y[c], Z[c] = ox + dx * e, PB[k] + (PB[k + 1] - PB[k]) * t + h - C.Under * size * (1 - smooth(h / (0.6 * size))), oz + dz * e
			U[c], V[c] = (self.born - back) * self.gap, PV[k] + (PV[k + 1] - PV[k]) * t
			W[c] = max((PW[k] + (PW[k + 1] - PW[k]) * t) * (0.45 + 0.55 * smooth(h / (1.5 * size))), -- where it lies down again the foam on the sea takes over
				 lip * smooth(1 - (most - e) / (C.Rim * size)) * smooth(h / size),
				 dense * smooth((h / size - C.Green[1]) / C.Green[2])) -- a great throw is white all through, green only low at her side
			M[c] = smooth(h / (4 * size))
			RIM[c], AGE[c] = max(most - e, 0) / size, age
		end
	end
	-- evened out along the hull, so that her lip is a line and not a row of teeth
	local evens = C.Evens + (self.heavy > 0 and C.EvensHeavy or 0)
	for _, A in { X, Y, Z, W, RIM, AGE } do
		for _ = 1, evens do
			for i = 1, w do
				local before = A[i]
				for c = i + w, i + (slices - 2) * w, w do
					local now = A[c]
					A[c] = before * 0.25 + now * 0.5 + A[c + w] * 0.25
					before = now
				end
			end
		end
	end
	for r = 0, slices - 1 do
		for i = 1, w do
			local c = r * w + i
			local e, q = i < w and c + 1 or c, i > 1 and c - 1 or c
			local d, u = r < slices - 1 and c + w or c, r > 0 and c - w or c
			local ax, ay, az, bx, by, bz = X[e] - X[q], Y[e] - Y[q], Z[e] - Z[q], X[d] - X[u], Y[d] - Y[u], Z[d] - Z[u]
			local mx, my, mz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
			local m = sqrt(mx * mx + my * my + mz * mz)
			if m > 1e-4 then
				NX[c], NY[c], NZ[c] = mx / m, my / m, mz / m
			else
				NX[c], NY[c], NZ[c] = 0, 1, 0
			end
		end
	end
end

-- A quiet pattern that joins up with itself, made once: 8 dots to 1.
local TILE = 256
local pattern: buffer? = nil
local function speckle(): buffer
	if pattern then
		return pattern
	end
	local out = buffer.create(TILE * TILE)
	local CELLS = TILE / 8
	local function hash(x: number, y: number): number
		local a = math.sin((x % CELLS) * 127.1 + (y % CELLS) * 311.7) * 43758.5453
		return a - floor(a)
	end
	for y = 0, TILE - 1 do
		local v = y / 8
		local j = floor(v)
		local fy = smooth(v - j)
		for x = 0, TILE - 1 do
			local u = x / 8
			local i = floor(u)
			local fx = smooth(u - i)
			local a, b = hash(i, j), hash(i, j + 1)
			a += (hash(i + 1, j) - a) * fx
			b += (hash(i + 1, j + 1) - b) * fx
			buffer.writeu8(out, y * TILE + x, floor((a + (b - a) * fy) * 255))
		end
	end
	pattern = out
	return out
end

-- Dots of its picture: across (slices) and down (from the planks outwards), with k dots from corner to corner.
function BowWave.dots(self: any, k: number): (number, number)
	return (self.slices - 1) * k, (self.points + C.More) * k
end

-- Paints what the skin looks like into out (its picture alone, 4 bytes a dot), after :lay(): the sea's colour where it is whole, white where it breaks, nothing where it is torn. Corner r, i lies k dots further across and down than the one before.
function BowWave.paint(self: any, out: buffer, k: number, tone: { number })
	local tile = speckle()
	local readu8, writeu32 = buffer.readu8, buffer.writeu32
	local w, wide = self.points + 1 + C.More, (self.slices - 1) * k
	local W, M, RIM, AGE, U, V = self.white, self.much, self.rim, self.age, self.u, self.v
	local tr, tg, tb = tone[1] * 0.75, tone[2] * 1.12, tone[3] * 1.06
	local none = floor(255 * tone[1]) + floor(255 * tone[2]) * 256 + floor(255 * tone[3]) * 65536 -- the edges beside nothing keep the water's colour
	local function n2(x: number, y: number): number
		return readu8(tile, floor(y * 8) % TILE * TILE + floor(x * 8) % TILE) / 255
	end
	local SEED = self.seed * 7
	local big = min(self.heavy * 1.6, 1) -- a great sheet tears in broad, shallow bays with a frayed edge; narrow deep ones would leave spikes
	local often, deep, frays = 1 - 0.45 * big, C.Bays * (1 - 0.6 * big), 1 + 1.4 * big
	for r = 0, self.slices - 2 do
		for i = 1, w - 1 do
			local a = r * w + i
			local b, c, d = a + w, a + 1, a + w + 1 -- b: the slice behind, c: further out, d: both
			local gone = max(M[a], M[b], M[c], M[d]) < 0.01
			for y = 0, k - 1 do
				local f = (y + 0.5) / k
				local o = (((i - 1) * k + y) * wide + r * k) * 4
				for x = 0, k - 1 do
					if gone then
						writeu32(out, o + x * 4, none)
						continue
					end
					local e = (x + 0.5) / k
					local p1, p2, p3, p4 = (1 - e) * (1 - f), e * (1 - f), (1 - e) * f, e * f
					local rim, age = RIM[a] * p1 + RIM[b] * p2 + RIM[c] * p3 + RIM[d] * p4, AGE[a] * p1 + AGE[b] * p2 + AGE[c] * p3 + AGE[d] * p4
					local along = (U[a] + (U[b] - U[a]) * e) / self.size + SEED
					-- gaps are cut into it from its outer edge, deeper the longer it flies: at 0 it is gone, up to 1 it thins
					local cut = smooth((n2(along * 0.3 * often, 3 + rim * 0.06) * 0.72 + n2(along * 0.8 * often, 8 + rim * 0.2) * 0.28 - 0.3) / 0.36)
					local rag = (n2(rim * 0.5, along * 0.7) - 0.5) * 3.2 + (n2(rim * 1.5 + 5, along * 1.7) - 0.5) * 1.8
					local left = (rim - age * (1 + deep * cut * (0.4 + 0.6 * age)) + rag * frays * max(age, 0.6 * big)) / 3.5 + 1 - age
					local v = V[a] * p1 + V[b] * p2 + V[c] * p3 + V[d] * p4
					if big > 0 then -- and holes open all over it
						left -= big * min(age * 1.3, 1) * max(n2(v * 0.3 + 20, along * 0.45 + 20) - C.Holes, 0) * 10
					end
					if left <= 0 then
						writeu32(out, o + x * 4, none)
						continue
					end
					local high, white = M[a] * p1 + M[b] * p2 + M[c] * p3 + M[d] * p4, W[a] * p1 + W[b] * p2 + W[c] * p3 + W[d] * p4
					local px, py = v * 0.22 + rim * 0.55 + n2(v * 0.3, along * 0.3) * 3, along * 0.8
					local a1, a2 = n2(px * 0.7, py * 0.45), n2(px * 1.9 + 7, py * 1.3 + 7)
					local from = 0.98 - white * 0.8
					local milk = smooth((a1 * 0.62 + a2 * 0.38 + 0.05 - from) / (0.2 + white * 0.1))
					if left < 0.9 and age > 0.25 then
						milk = max(milk, (1 - smooth((left - 0.1) / 0.8)) * smooth((age - 0.25) / 0.35) * smooth((a2 - 0.42) / 0.2))
					end
					local solid = max(milk * 0.95, C.Body * smooth(high * 4) * (0.6 + 0.4 * smooth(left - 0.3))) * smooth(left / 0.75)
					local glass, foam = (0.72 + 0.45 * a1) * (1 - milk), (0.74 + 0.26 * a2) * milk
					writeu32(out, o + x * 4, floor(255 * min(tr * glass + foam * 0.95, 1)) + floor(255 * min(tg * glass + foam, 1)) * 256 + floor(255 * min(tb * glass + foam, 1)) * 65536 + floor(255 * solid) * 0x1000000)
				end
			end
		end
	end
end

return BowWave
