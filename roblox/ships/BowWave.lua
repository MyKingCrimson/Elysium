--!strict
--!native
--!optimize 2
-- Purpose: the wave a hull throws aside, as one unbroken skin of water. The sea ahead of her is cut into upright slices that stand still in the world; her planks push the water of every slice up and outwards, it rises as a smooth swell, leans over, thins at its lip, falls on its own arc and strikes the sea. Plain numbers, no instances.
-- Dependencies: none. Lengths grow with size (1 = something of 100 studs), times and speeds with its square root.
-- Public: new(slices, points, gap, size) -> wave (one side of a hull); :birth(x, z, outX, outZ); :step(dt, sea, touch, struck) with sea(x, z) -> height, touch(x, z, slice) -> how far out the plank stands (nil: she is past or out of the water), push in studs/s, struck(x, z, vx, vz, blow); :lay() fills .x .y .z .nx .ny .nz .white .much .u .v of .faces; .live slices are in use.

local clamp, max, min, floor, sqrt, exp, noise = math.clamp, math.max, math.min, math.floor, math.sqrt, math.exp, math.noise

local C = {
	Fall = 31, -- studs/s2
	Near = 0.55, Grows = 1.1, More = 6, -- studs between the first two bits of a slice, each next one so many times farther; corners more than bits
	Reach = 3.4, Quick = 22, -- how far into the water her push is felt; how soon the water follows it
	Up = 0.95, Out = 0.62, Lets = 10, -- the way it is thrown; so high over the sea it is free of her
	Clings = 3, Sides = 7, -- how strongly water keeps up with the water next to it, across and along
	Drag = 0.12, Rest = 2.6, -- of the air; how soon water that lies on the sea again loses its way
	Hits = 5, Back = 0.2, Keeps = 0.45, -- falling faster than this it splashes; the share it bounces, the share of its way it keeps
	Thin = { 2.2, 4.6 }, -- drawn out so many times its length it begins to whiten, and is torn
	Feeds = 1, -- so far from the planks the last bit may be before fresh water comes in behind it
	Under = 0.35, -- where it lies flat it is drawn so far under the sea, which has it back
	Evens = 3, -- times the slices are evened out against each other
	Ripples = 0.26, -- no wave is even
}

local BowWave = {}
BowWave.__index = BowWave

export type Sea = (number, number) -> number
export type Touch = (number, number, number) -> (number?, number, number)
export type Struck = (number, number, number, number, number) -> ()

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
		slices = slices, points = points, gap = gap, size = size, slow = sqrt(size), first = first, last = len, len = zeros(many), vv = zeros(many), pe = {}, ph = {}, pb = {}, pv = {}, ps = {}, run = {}, faces = faces, corners = corners,
		x = zeros(corners), y = zeros(corners), z = zeros(corners), nx = zeros(corners), ny = table.create(corners, 1), nz = zeros(corners), white = zeros(corners), much = zeros(corners), u = zeros(corners), v = zeros(corners),
		-- every slice: where it stands, which way is out, where the plank is; every bit in it: how far out, how high over the sea, its speeds
		ox = zeros(slices), oz = zeros(slices), dx = zeros(slices), dz = zeros(slices), at = zeros(slices), was = zeros(slices), hold = table.create(slices, false), base = zeros(many),
		e = zeros(many), h = zeros(many), ve = zeros(many), vh = zeros(many), a = zeros(slices),
		newest = 0, born = 0, live = 0,
	}, BowWave)
end

-- Fresh water at the planks: every bit moves one place outwards, the one that is needed least makes room.
local function feed(self: any, row: number, plank: number)
	local n = self.points
	local E, H, VE, VH, B, L, V = self.e, self.h, self.ve, self.vh, self.base, self.len, self.vv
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
		E[o], H[o], VE[o], VH[o], B[o], L[o], V[o] = E[o - 1], H[o - 1], VE[o - 1], VH[o - 1], B[o - 1], L[o - 1], V[o - 1]
	end
	local o = row + 1
	local gap = max(E[o] - plank, 0.1)
	E[o], H[o], VE[o], VH[o], L[o], V[o] = plank, 0, 0, 0, gap, V[o] - gap
end

-- A new slice where her stem cuts in now.
function BowWave.birth(self: any, x: number, z: number, outX: number, outZ: number)
	self.newest = self.newest % self.slices + 1
	self.born += 1
	self.live = min(self.live + 1, self.slices)
	local s, n = self.newest, self.points
	self.ox[s], self.oz[s], self.dx[s], self.dz[s], self.at[s], self.was[s], self.hold[s] = x, z, outX, outZ, 0, 0, true
	for i = 1, n do
		local o = (s - 1) * n + i
		self.e[o], self.h[o], self.ve[o], self.vh[o], self.base[o], self.len[o], self.vv[o] = self.first[i], 0, 0, 0, 0, self.last[i], self.first[i]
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

function BowWave.step(self: any, dt: number, sea: Sea, touch: Touch, struck: Struck?)
	local n, slow, size = self.points, self.slow, self.size
	local E, H, VE, VH, VV = self.e, self.h, self.ve, self.vh, self.vv
	local reach, lets = C.Reach * size, C.Lets * size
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
		local moved = 0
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
		local wild = 1 + C.Ripples * noise((self.born - back) * self.gap / size * 0.12, 3.7, 0) * 2 + C.Ripples * noise((self.born - back) * self.gap / size * 0.31, 9.1, 0)
		push *= wild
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
					local up, out = push * C.Up * felt, max(push * C.Out, moved) * felt
					if vh < up then
						vh += (up - vh) * k
					end
					if ve < out then
						ve += (out - ve) * k
					end
				end
			end
			if h > 0 or vh > 0 then
				vh = vh * air - C.Fall * dt
				h += vh * dt
				ve *= air
				if h <= 0 then
					if vh < -C.Hits * slow and struck then
						local out = e
						struck(ox + dx * out, oz + dz * out, dx * ve, dz * ve, -vh / slow)
					end
					h, vh, ve = 0, vh < -2 * slow and -vh * C.Back or 0, ve * C.Keeps
				end
			else
				ve *= rest
			end
			e += ve * dt
			E[o], H[o], VE[o], VH[o] = e, h, ve, vh
		end
		-- the water under it: the sea at three places, a curve between
		local far = E[row + n]
		local a, b, c = sea(ox, oz), sea(ox + dx * far * 0.5, oz + dz * far * 0.5), sea(ox + dx * far, oz + dz * far)
		for i = 1, n do
			local t = E[row + i] / far
			self.base[row + i] = a * (1 - t) * (1 - 2 * t) + 4 * b * t * (1 - t) + c * t * (2 * t - 1)
		end
		self.a[s] = a
	end
end

function BowWave.lay(self: any)
	local n, w, slices = self.points, self.points + 1 + C.More, self.slices
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local E, H, base, len = self.e, self.h, self.base, self.len
	local VV, size = self.vv, self.size
	local PE, PH, PB, PV, PS, run = self.pe, self.ph, self.pb, self.pv, self.ps, self.run
	for r = 0, slices - 1 do
		local back = min(r, max(self.live - 1, 0))
		local s = (self.newest - 1 - back) % slices + 1
		local row = (s - 1) * n
		local ox, oz, dx, dz = self.ox[s], self.oz[s], self.dx[s], self.dz[s]
		local old = smooth((self.live - 1 - back) / 4) -- the last ones melt into the sea
		-- the slice's line from the plank outwards; corners are dealt out along it evenly, more where it stands high
		PE[1], PH[1], PB[1], PV[1], PS[1], run[1] = min(self.at[s] - 0.4, E[row + 1]), 0, base[row + 1], VV[row + 1] - 0.5, 0, 0
		for i = 1, n do
			local o = row + i
			local h = H[o] * old
			PE[i + 1], PH[i + 1], PB[i + 1], PV[i + 1] = E[o], h, base[o], VV[o]
			local de, dh = E[o] - PE[i], h - PH[i]
			local long = sqrt(de * de + dh * dh)
			PS[i + 1] = i > 1 and long / len[o - 1] or 1
			run[i + 1] = run[i] + long * (0.25 + 0.75 * smooth((h + PH[i]) / size)) + 1e-4
		end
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
			W[c] = smooth((PS[k + 1] - C.Thin[1]) / (C.Thin[2] - C.Thin[1])) * smooth(h / (0.5 * size))
			M[c] = i == w and 0 or 1
		end
	end
	-- evened out along the hull, so that her lip is a line and not a row of teeth
	for _, A in { X, Y, Z } do
		for _ = 1, C.Evens do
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

return BowWave
