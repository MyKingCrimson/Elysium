--!strict
--!native
--!optimize 2
-- Purpose: water thrown out of the sea as one connected sheet: it leaves along a line, rises, thins, bends over, tears into webs, strands and beads and falls back. Plain numbers, no instances; knows nothing of what threw it (bows, leviathans).
-- Dependencies: none. Colour and light are the caller's: the picture says how white, how thick and how much water there is.
-- Public: new(shape) -> sheet; :launch(strip, i, x, y, z, vx, vy, vz, force) for every point of the line before each :step(dt, surface, landed, hold?); :drop(x, y, z, vx, vy, vz, size, mist?); :lay(ex, ey, ez) fills .x .y .z .nx .ny .nz .u .v .a (clearness, 1 but for mist) of .faces (u < 0: a loose drop, u + 2 and v run -1..1 across it); :paint(out) fills the picture, .width by .height, repeats downwards; .flying = anything in the air; .windX .windZ.

local clamp, max, min, sin, floor, sqrt, noise, abs = math.clamp, math.max, math.min, math.sin, math.floor, math.sqrt, math.noise, math.abs
local readu8, writeu8, writeu32 = buffer.readu8, buffer.writeu8, buffer.writeu32

-- For water thrown by something of 100 studs. Lengths grow with size, times and speeds with its square root.
local C = {
	Every = 0.075, -- seconds between two rows of water
	Fall = 31, Air = 0.35, -- studs/s2; drag of the air
	Leaves = 3.2, Firm = 5, -- thrown slower than this it is no sheet; from there on to a whole one
	Whole = 0.16, Holds = 1.05, -- a sheet thrown at 20 studs/s stays whole so long, then tears for so long
	Ragged = 0.6, Bursts = 9, -- how torn the crest of a blow is, and how much harder than the row before it a throw must be to count as one
	Stray = 0.3, -- no two bits fly quite the same way: strands wander
	Pulls = 3.3, -- how many times its width a bit may be pulled before it tears
	Apart = 1.5, -- how far the two skins part each second
	Beads = 7, Sheds = 2.6, Bead = { 0.05, 0.2 }, -- from which throw it sheds loose drops, how many a second, their size in studs
	Mist = 0.4, Puff = { 1.6, 3.4 }, Hangs = 1.1, Spray = 1.5, Veil = 0.2, -- which share of them is a soft puff of fine spray, its size in studs, how long it hangs, how long a patch of heavy spray lives, how thick it is
	Milk = 0.5, Edge = 7, -- how white whole water is; how sharp its edges
	Foot = 0.8, -- how torn it is where it goes into the sea
	Haze = 0.3, -- how much fine spray hangs where a sheet has just torn
	Thin = 0.5, -- a body of water (shape.body) stays whole until it is this thin, in studs; then its lip breaks
	Sinks = 5, -- studs/s with which it goes under where it has landed
}

-- strips: separate lines (port and starboard); points along each; rows of water in the air; fine: picture dots between two points; skins 1 or 2; drops; size in studs of what throws it; gap: studs between two points; ends: how torn the two ends of the line are (none on a ring); body: how thick the water leaves, in studs for 100 of size: a solid swell with a thin lip (needs 2 skins) and not a film
export type Shape = { strips: number, points: number, rows: number, fine: number, skins: number, drops: number, size: number, gap: number, ends: number?, body: number? }
export type Surface = (number, number) -> number
export type Landed = (number, number, number, number, number, number) -> () -- strip, x, z, vx, vz, how much water (about 0..1.3)
export type Hold = (any, number, number) -> () -- sheet, strip, which bit: the caller may push it out of its own body or set .down

local ThrownSheet = {}
ThrownSheet.__index = ThrownSheet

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

-- How a sheet tears: webs between strands first, then the strands into drops. Sideways along the hull, down the way it flies.
local function tearing(w: number, h: number): buffer
	local field = table.create(w * h, 0)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local u, v = x / w, y / h
			local bend = 0.06 * (grain(u * 9, v * 14, 9, 14, 1) - 0.5) + 0.03 * (grain(u * 24, v * 34, 24, 34, 2) - 0.5)
			local p = u + bend
			local strand = grain(p * 26, v * 17, 26, 17, 3) * 0.5 + grain(p * 70, v * 48, 70, 48, 4) * 0.5
			local web = grain(p * 38, v * 40, 38, 40, 5)
			local bead = grain(p * 95, v * 118, 95, 118, 6)
			field[y * w + x + 1] = 0.42 * strand + 0.28 * web + 0.3 * bead
		end
	end
	return even(field)
end

local torn: { [number]: buffer } = {}

function ThrownSheet.new(shape: Shape)
	local n, rows, strips, skins, fine = shape.points, shape.rows, shape.strips, shape.skins, shape.fine
	local cells = strips * skins * (rows + 1) * n
	local faces = {}
	for q = 0, strips * skins - 1 do
		for r = 0, rows - 1 do
			for i = 1, n - 1 do
				local a = q * (rows + 1) * n + r * n + i
				table.insert(faces, { a, a + 1, a + n })
				table.insert(faces, { a + 1, a + n + 1, a + n })
			end
		end
	end
	for d = 0, shape.drops - 1 do
		local a = cells + d * 4 + 1
		table.insert(faces, { a, a + 1, a + 2 })
		table.insert(faces, { a + 1, a + 3, a + 2 })
	end
	local corners = cells + shape.drops * 4
	local function zeros(many: number): { number }
		return table.create(many, 0)
	end
	local w, h = (n - 1) * fine, rows * fine
	if not torn[w * 4096 + h] then
		torn[w * 4096 + h] = tearing(w, h)
	end
	local many, lip = strips * rows * n, strips * n
	local size = shape.size / 100
	return setmetatable({
		strips = strips, points = n, rows = rows, skins = skins, fine = fine, faces = faces, corners = corners, cells = cells,
		size = size, slow = sqrt(size), gap = shape.gap, ends = shape.ends or 0, body = shape.body and shape.body * size, thick = zeros(many), front = zeros(many), width = w * strips * skins, height = h, one = w, torn = torn[w * 4096 + h],
		x = zeros(corners), y = zeros(corners), z = zeros(corners), nx = zeros(corners), ny = table.create(corners, 1), nz = zeros(corners), u = zeros(corners), v = zeros(corners), a = table.create(corners, 1),
		-- the line it leaves from, now
		lx = zeros(lip), ly = zeros(lip), lz = zeros(lip), lvx = zeros(lip), lvy = zeros(lip), lvz = zeros(lip), lforce = zeros(lip),
		-- bits of water, row by row
		px = zeros(many), py = zeros(many), pz = zeros(many), vx = zeros(many), vy = zeros(many), vz = zeros(many), force = zeros(many), age = table.create(many, 99), down = table.create(many, 1), tear = table.create(many, 1), area = table.create(many, 1), ragged = zeros(many), reach = zeros(many),
		row = 0, due = 0, born = 0, flying = false, placed = false,
		drops = shape.drops, dx = zeros(shape.drops), dy = zeros(shape.drops), dz = zeros(shape.drops), dvx = zeros(shape.drops), dvy = zeros(shape.drops), dvz = zeros(shape.drops), dsize = zeros(shape.drops), dage = table.create(shape.drops, 99), dspray = table.create(shape.drops, false), dmist = table.create(shape.drops, false), nextDrop = 0, count = 0,
		windX = 0, windZ = 0,
	}, ThrownSheet)
end

-- Where point i of a strip's line is now, how fast water leaves it there and with what force (studs/s; under C.Leaves nothing flies).
function ThrownSheet.launch(self: any, strip: number, i: number, x: number, y: number, z: number, vx: number, vy: number, vz: number, force: number)
	local c = (strip - 1) * self.points + i
	self.lx[c], self.ly[c], self.lz[c], self.lvx[c], self.lvy[c], self.lvz[c], self.lforce[c] = x, y, z, vx, vy, vz, force
end

function ThrownSheet.drop(self: any, x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, mist: boolean?, spray: boolean?)
	if self.drops == 0 then
		return
	end
	local i = self.nextDrop % self.drops + 1
	self.nextDrop = i
	self.dx[i], self.dy[i], self.dz[i], self.dvx[i], self.dvy[i], self.dvz[i], self.dsize[i], self.dage[i], self.dmist[i], self.dspray[i] = x, y, z, vx, vy, vz, size, 0, mist == true, spray == true
end

function ThrownSheet.step(self: any, dt: number, surface: Surface, landed: Landed?, hold: Hold?)
	local n, rows, slow = self.points, self.rows, self.slow
	local every, holds, fall, leaves = C.Every * slow, C.Holds * slow, C.Fall, C.Leaves * slow
	-- every so often a new row leaves; between two rows the youngest is still on its way
	if not self.placed then -- water not yet thrown waits at its line, or the skin is drawn out to the world's middle
		self.placed = true
		for o = 1, self.strips * rows * n do
			local c = (o - 1) // (rows * n) * n + (o - 1) % n + 1
			self.px[o], self.py[o], self.pz[o] = self.lx[c], self.ly[c] - 2 * self.size, self.lz[c]
		end
	end
	self.due += dt
	if self.due >= every then
		self.due -= every
		self.row = (self.row + 1) % rows
		self.born += 1
		local fine = self.body and 0.31 or 0.83 -- a body of water bends in long curves
		for q = 1, self.strips do
			for i = 1, n do
				local c, o = (q - 1) * n + i, ((q - 1) * rows + self.row) * n + i
				local stray = self.lforce[c] * (self.body and C.Stray * 0.35 or C.Stray)
				self.px[o], self.py[o], self.pz[o] = self.lx[c], self.ly[c], self.lz[c]
				self.vx[o] = self.lvx[c] + noise(i * fine, self.born * 0.61, q * 5.3) * stray
				self.vy[o] = self.lvy[c] + noise(i * fine * 0.86, self.born * 0.53, q * 7.9) * stray * 0.7
				self.vz[o] = self.lvz[c] + noise(i * fine, self.born * 0.61, q * 9.7) * stray
				local before = ((q - 1) * rows + (self.row - 1) % rows) * n + i
				self.ragged[o] = max(clamp((self.lforce[c] - self.force[before]) / (C.Bursts * slow), 0, 1), self.ragged[before] * 0.62) * C.Ragged -- the first water of a blow is its crest: it goes in fingers from the start
				self.front[o] = max(clamp((self.lforce[c] - self.force[before]) / (C.Bursts * 0.5 * slow), 0, 1), self.front[before] * 0.66) -- how near the lip of its blow it is
				self.force[o], self.age[o], self.tear[o] = self.lforce[c], 0, 0
				self.down[o] = self.lforce[c] > leaves and 0 or 1
			end
		end
	end
	local windX, windZ = self.windX, self.windZ
	local px, py, pz, vx, vy, vz, down, age, force, tear = self.px, self.py, self.pz, self.vx, self.vy, self.vz, self.down, self.age, self.force, self.tear
	local life = every * rows + 0.2 * slow
	local flying, body = false, self.body
	for q = 1, self.strips do
		for o = (q - 1) * rows * n + 1, q * rows * n do
			local old = age[o] + dt
			age[o] = old
			if old > life then
				continue
			end
			if down[o] == 1 then
				-- it is sea again and sinks into it, so what still flies stays joined to the water
				local y = surface(px[o], pz[o])
				px[o] += vx[o] * 0.4 * dt
				pz[o] += vz[o] * 0.4 * dt
				if not body then
					tear[o] = min(tear[o] + dt * 6 / slow, 1.1)
				end
				py[o] = max(min(py[o], y - 0.3) - C.Sinks * slow * dt, y - 3.5 * self.size)
				continue
			end
			flying = true
			local loose = smooth(old / holds)
			local drag = C.Air / slow * (0.25 + loose) * dt
			vx[o] += (windX - vx[o]) * drag
			vz[o] += (windZ - vz[o]) * drag
			vy[o] -= fall * dt + vy[o] * drag * 0.6
			px[o] += vx[o] * dt
			py[o] += vy[o] * dt
			pz[o] += vz[o] * dt
			if hold then
				hold(self, q, o)
				if down[o] == 1 then
					continue
				end
			end
			-- how far this bit has torn: with time, and sooner if it was thrown lightly
			local hard = force[o] / slow
			local whole = clamp((old - C.Whole * slow * hard / 20) / (holds * (0.45 + hard / 28)), 0, 1)
			if not body then
				tear[o] = whole + self.ragged[o] * (1 - whole) * min(old / (0.12 * slow), 1)
			end
			if vy[o] < 0 and py[o] < surface(px[o], pz[o]) - 0.25 then
				down[o], tear[o] = 1, body and tear[o] or max(tear[o], C.Foot)
				if landed then
					landed(q, px[o], pz[o], vx[o], vz[o], min(hard / 24, 1.3))
				end
			elseif self.drops > 0 and tear[o] > 0.2 and hard > C.Beads then
				self.count += 1
				local g = self.count
				if hash(g, 1, 3) < dt / slow * C.Sheds * self.drops / 200 then
					local s = slow * 6
					local mist = hash(g, 6, 3) < C.Mist
					self:drop(px[o], py[o], pz[o], vx[o] + (hash(g, 2, 3) - 0.5) * s, vy[o] + (hash(g, 3, 3) - 0.4) * s, vz[o] + (hash(g, 4, 3) - 0.5) * s, (mist and C.Puff[1] + C.Puff[2] * hash(g, 5, 3) or C.Bead[1] + C.Bead[2] * hash(g, 5, 3) ^ 3) * self.size * (mist and self.size > 1.5 and 0.5 or 1), mist and self.size <= 1.5, mist and self.size > 1.5) -- at a great side fine spray would hang there like smoke
				end
			end
		end
	end
	for i = 1, self.drops do
		if self.dage[i] < (self.dmist[i] and C.Hangs or self.dspray[i] and C.Spray or 4) * slow then
			flying = true
			self.dage[i] += dt
			local mist = self.dmist[i]
			local drag = C.Air / slow * dt * (mist and 6 or self.dspray[i] and 3 or 1) -- fine spray is soon carried by the air alone
			self.dvx[i] += (windX - self.dvx[i]) * drag
			self.dvz[i] += (windZ - self.dvz[i]) * drag
			self.dvy[i] -= fall * dt * (mist and 0.35 or 1) + self.dvy[i] * drag * 0.6
			self.dx[i] += self.dvx[i] * dt
			self.dy[i] += self.dvy[i] * dt
			self.dz[i] += self.dvz[i] * dt
			if self.dvy[i] < 0 and self.dy[i] < surface(self.dx[i], self.dz[i]) then
				self.dage[i] = 99
			end
		end
	end
	self.flying = flying
end

-- Where every corner stands now, in the caller's world. Call before :paint().
function ThrownSheet.lay(self: any, ex: number, ey: number, ez: number)
	local n, rows, strips = self.points, self.rows, self.strips
	local X, Y, Z, NX, NY, NZ, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.u, self.v
	local px, py, pz, area = self.px, self.py, self.pz, self.area
	local every, all = C.Every * self.slow, strips * self.skins
	-- how far each bit has been pulled apart from its neighbours: it can't stay whole for ever
	local gap, tall = self.gap, every * 30 * self.slow
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			for i = 1, n - 1 do
				local a, b = (q * rows + r) * n + i, (q * rows + (r + 1) % rows) * n + i
				local x, y, z = px[a + 1] - px[a], py[a + 1] - py[a], pz[a + 1] - pz[a]
				local d = sqrt(x * x + y * y + z * z) / gap
				if r ~= self.row then
					x, y, z = px[b] - px[a], py[b] - py[a], pz[b] - pz[a]
					d = max(d, sqrt(x * x + y * y + z * z) / tall)
				end
				self.reach[a] = d
			end
		end
	end
	-- and where one is gone, what touches it goes too, or its rim would be drawn out across the gap as a line
	local wide, far = self.reach, C.Pulls * 2
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			local a, b, c = (q * rows + r) * n, (q * rows + (r + 1) % rows) * n, (q * rows + (r - 1) % rows) * n
			for i = 1, n - 1 do
				local d = wide[a + i]
				if d < far and (wide[b + i] >= far or wide[c + i] >= far or i > 1 and wide[a + i - 1] >= far or i < n - 1 and wide[a + i + 1] >= far) then
					d = far
				end
				area[a + i] = d
			end
		end
	end
	if self.body then
		self:swell()
	end
	for q = 1, strips do
		local base = (q - 1) * (rows + 1) * n
		for r = 0, rows do
			for i = 1, n do
				local c = base + r * n + i
				U[c] = ((q - 1) + (i - 1) / (n - 1) * 0.98 + 0.01) / all
				if r == 0 then
					local o = (q - 1) * n + i
					X[c], Y[c], Z[c] = self.lx[o], self.ly[o] - 0.5 * self.size, self.lz[o]
					V[c] = (self.born % rows + self.due / every) / rows
				else
					local o = ((q - 1) * rows + (self.row - r + 1) % rows) * n + i
					X[c], Y[c], Z[c] = px[o], py[o], pz[o]
					V[c] = (self.born % rows - r + 1) / rows
				end
			end
		end
		for r = 0, rows do
			for i = 1, n do
				local c = base + r * n + i
				local e, w = i < n and c + 1 or c, i > 1 and c - 1 or c
				local d, u = r < rows and c + n or c, r > 0 and c - n or c
				local ax, ay, az, bx, by, bz = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w], X[d] - X[u], Y[d] - Y[u], Z[d] - Z[u]
				local mx, my, mz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
				local m = sqrt(mx * mx + my * my + mz * mz)
				if m > 1e-4 then
					m = my < 0 and -m or m
					NX[c], NY[c], NZ[c] = mx / m, my / m, mz / m
				end
			end
		end
	end
	-- the second skin: the same water a little apart, torn in its own way, so that it has depth
	if self.skins > 1 then
		local many = strips * (rows + 1) * n
		local part, late = C.Apart * self.slow, 1.4 * self.slow
		for q = 1, strips do
			for r = 0, rows do
				for i = 1, n do
					local c = (q - 1) * (rows + 1) * n + r * n + i
					local d = c + many
					if self.body then
						local t = r == 0 and self.thick[((q - 1) * rows + self.row) * n + i] or self.thick[((q - 1) * rows + (self.row - r + 1) % rows) * n + i]
						local hx, hy, hz = NX[c] * t * 0.5, NY[c] * t * 0.5, NZ[c] * t * 0.5
						X[d], Y[d], Z[d], X[c], Y[c], Z[c] = X[c] - hx, Y[c] - hy, Z[c] - hz, X[c] + hx, Y[c] + hy, Z[c] + hz
						NX[d], NY[d], NZ[d], U[d], V[d] = -NX[c], -NY[c], -NZ[c], U[c] + strips / all, V[c]
						continue
					end
					local off = r == 0 and 0 or min(self.age[((q - 1) * rows + (self.row - r + 1) % rows) * n + i], late) * part * (0.75 + noise(i * 0.31, (self.born - r) * 0.13, q * 3.3))
					X[d], Y[d], Z[d] = X[c] + NX[c] * off, Y[c] + NY[c] * off, Z[c] + NZ[c] * off
					NX[d], NY[d], NZ[d], U[d], V[d] = NX[c], NY[c], NZ[c], U[c] + strips / all, V[c]
				end
			end
		end
	end
	for i = 1, self.drops do
		local c = self.cells + (i - 1) * 4
		local x, y, z = self.dx[i], self.dy[i], self.dz[i]
		local lx, ly, lz = ex - x, ey - y, ez - z
		local far = sqrt(lx * lx + ly * ly + lz * lz)
		local mist = self.dmist[i]
		local spray = self.dspray[i]
		local old = self.dage[i] / ((mist and C.Hangs or spray and C.Spray or 4) * self.slow)
		local live = old < 1 and far > 14
		if not live then
			x, y, z = self.lx[1], self.ly[1] - 2 * self.size, self.lz[1]
		end
		local vx, vy, vz = self.dvx[i], self.dvy[i], self.dvz[i]
		local sp = max(sqrt(vx * vx + vy * vy + vz * vz), 0.1)
		local tx, ty, tz = vx / sp, vy / sp, vz / sp
		local ax, ay, az = ty * lz - tz * ly, tz * lx - tx * lz, tx * ly - ty * lx
		local m = max(sqrt(ax * ax + ay * ay + az * az), 1e-3)
		local size = not live and 0 or mist and self.dsize[i] * (0.5 + old) or spray and self.dsize[i] * (0.55 + 0.9 * old) or min(self.dsize[i], far * 0.007)
		local veil = mist and C.Veil * min(old * 6, 1) * (1 - old) or spray and 1 - max(old - 0.45, 0) / 0.55 or 1
		local wide = live and max(size, far * 0.0006) / m or 0
		local long = spray and size * 1.7 or mist and size * 1.15 or size * (1.2 + sp * 0.08)
		for j = 0, 3 do
			local e, d = j % 2 * 2 - 1, j < 2 and 1 or -1
			local k = c + j + 1
			X[k], Y[k], Z[k] = x + ax * wide * e + tx * long * d, y + ay * wide * e + ty * long * d, z + az * wide * e + tz * long * d
			U[k], V[k], self.a[k] = spray and -6 + (i % 2 == 0 and e or -e) or -2 + e, spray and i % 4 < 2 and -d or d, veil -- a patch of spray is turned four ways
		end
	end
end

-- A body of water: thick where it leaves, thin towards its lip and its ends, thinner the further it is drawn out; where it is too thin it breaks.
function ThrownSheet.swell(self: any)
	local n, rows, strips, slow = self.points, self.rows, self.strips, self.slow
	local force, age, front, thick, tear, area, life = self.force, self.age, self.front, self.thick, self.tear, self.area, C.Every * self.slow * self.rows
	local least = C.Leaves * slow
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			local a = (q * rows + r) * n
			local b, c = (q * rows + (r + 1) % rows) * n, (q * rows + (r - 1) % rows) * n
			local newest = r == self.row
			for i = 1, n do
				local o = a + i
				local t = 0
				if force[o] > least and age[o] < life then
					-- how strongly its neighbours were thrown: at the rim of a blow the body closes
					local side = min(i > 1 and force[o - 1] or force[o] * 0.4, i < n and force[o + 1] or 0)
					local line = min(newest and force[o] or force[b + i], force[c + i])
					local full = clamp((min(side, line) - least) / (6 * slow), 0, 1)
					t = self.body * clamp(force[o] / (22 * slow), 0.3, 1.25) * (1 - 0.92 * front[o]) * full / max(area[o] * 0.7, 1)
				end
				thick[o] = t
				tear[o] = clamp(1 - t / (C.Thin * self.size), 0, 1) * min(age[o] / (0.25 * slow), 1)
			end
		end
	end
end

-- r = how white, g = how thick, a = how much water there is (nothing where it is torn).
function ThrownSheet.paint(self: any, out: buffer, tone: { number }?)
	local n, rows, fine, w, h, strips = self.points, self.rows, self.fine, self.one, self.height, self.strips
	local pattern, stride, newest = self.torn, self.width, self.row
	local tear, force, area, slow, ends = self.tear, self.force, self.area, self.slow, self.ends
	local FROM, SOFT, PULLS = C.Leaves * slow, C.Firm * slow, C.Pulls
	for p = 0, strips * self.skins - 1 do
		local q = p % strips
		local hazy = p < strips and 0 or C.Haze
		local more = p < strips and 0 or 0.12 -- the outer skin is the thinner one
		local turn = p * 37 -- no two are twins
		for y = 0, h - 1 do
			-- this line of the picture lies between two rows of water
			local r = floor(y / fine)
			local f = (y + 0.5) / fine - r
			local a = (q * rows + r) * n
			local b = r == newest and a or (q * rows + (r + 1) % rows) * n -- the next one has not left yet
			for i = 1, n - 1 do
				local p00, p10, p01, p11 = force[a + i], force[a + i + 1], force[b + i], force[b + i + 1]
				local most = max(p00, p10, p01, p11)
				local o = (y * stride + p * w + (i - 1) * fine) * 4
				local pulled = clamp((area[a + i] - 1.6) / (PULLS * 2 - 1.6), 0, 1)
				if most < FROM or pulled >= 1 then
					for x = 0, fine - 1 do
						writeu32(out, o + x * 4, 0xFFFFFF) -- white though there is nothing, or the edges beside it would turn grey
					end
					continue
				end
				pulled += more
				-- too light a throw is no sheet at all
				local t00, t10 = max(tear[a + i], 1 - (p00 - FROM) / SOFT), max(tear[a + i + 1], 1 - (p10 - FROM) / SOFT)
				local t01, t11 = max(tear[b + i], 1 - (p01 - FROM) / SOFT), max(tear[b + i + 1], 1 - (p11 - FROM) / SOFT)
				local last = most > FROM + SOFT and pulled < 0.35 and max(tear[a + i], tear[a + i + 1], tear[b + i], tear[b + i + 1]) <= 1 and 0.93 or 1.1 -- the last beads fall all the way
				for x = 0, fine - 1 do
					local e = (x + 0.5) / fine
					local t = min((t00 * (1 - e) + t10 * e) * (1 - f) + (t01 * (1 - e) + t11 * e) * f + pulled + ends * max(1 - (i - 1 + e) / 3.5, 1 - (n - i - e) / 5, 0), last)
					local kept = readu8(pattern, ((y + turn) % h) * w + (i - 1) * fine + x) / 255
					local there = kept - t * 1.12 + 0.06
					local spray = clamp(1 - abs(t - 0.62) * 2.7, 0, 1) * hazy * (0.4 + kept)
					local solid = max(clamp(there * C.Edge, 0, 1), spray)
					local rim = 1 - clamp(there * 5, 0, 1) -- the edge of a hole is a thick bright bead
					local white = clamp(C.Milk + t * 0.9 + rim * 0.3 + 1.1 * (max(kept, spray * 4) - 0.62), 0, 1)
					local bright = clamp(kept * 1.25 - t * 0.3, 0, 1)
					if tone then -- finished colours, for who can't mix them while drawing
						local glass, foam = (1.05 - 0.35 * bright) * (1 - white), (0.7 + 0.3 * bright) * white
						writeu32(out, o + x * 4, floor(255 * min(tone[1] * glass + foam, 1)) + floor(255 * min(tone[2] * glass + foam, 1)) * 256 + floor(255 * min(tone[3] * glass + foam, 1)) * 65536 + floor(255 * solid * (0.6 + 0.37 * white)) * 0x1000000)
					else
						writeu32(out, o + x * 4, floor(white * 255) + floor(255 * bright) * 256 + floor(255 * solid) * 0x1000000)
					end
				end
			end
		end
	end
end

return ThrownSheet
