--!strict
-- Purpose: the water one hull throws up: torn sheets that rise where her side meets the sea, fall back and run off aft, drops, mist, and water pouring off a flooded deck. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Splash), ShipSim; the sea's height is passed in.
-- Public: ShipSplash.new(hullId, level) -> splash; splash:step(state, height, t, dt) (then .port, .star 0..1 = water fallen back on each side, .events, .busy); splash:lay() fills .x .y .z3 .u .v .a, corner by corner; .faces; ShipSplash.paint(w, h) -> buffer.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local C = ShipConfig.Splash
local clamp, max, min, abs, sin, cos, floor, sqrt, exp, noise = math.clamp, math.max, math.min, math.abs, math.sin, math.cos, math.floor, math.sqrt, math.exp, math.noise

type Side = {
	turn: number, middle: number, -- +1 starboard, -1 port; where her keel lies
	h: { number }, v: { number }, o: { number }, q: { number }, -- of each column of water: height, its speed, how far out it stands, how fast it goes there
	sunk: { number }, sea: { number }, wx: { number }, wz: { number }, -- how deep the plank there lies, the surface beside it, and where that is
	wait: number, last: number, -- until the next burst of drops, and how hard the last one was
}

local ShipSplash = {}
ShipSplash.__index = ShipSplash

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

local function lines(id: string): any
	local mine = ShipConfig.Lines[id]
	if mine then
		return mine
	end
	local h = ShipConfig.hull(id)
	local low, high = {}, {}
	for i, share in { 0.08, 0.5, 0.8, 0.95, 1, 1, 0.95, 0.85, 0.6 } do
		low[i], high[i] = h.beam * 0.46 * share, h.beam * 0.5 * (share + (1 - share) * 0.35)
	end
	return { x = 0, y = (h.sit or ShipConfig.Sim.Sit) * h.draft, up = h.beam * 0.15, bow = -h.length * 0.46, stern = h.length * 0.46, low = low, high = high }
end

function ShipSplash.new(id: string, level: number)
	local n, rows, layers = C.Columns[level], C.Rows[level], C.Layers[level]
	local hull, line = ShipConfig.hull(id), lines(id)
	local long = line.stern - line.bow
	local sides: { Side } = {}
	for _, middle in line.x > 0 and { line.x, -line.x } or { 0 } do
		for turn = -1, 1, 2 do
			table.insert(sides, {
				turn = turn, middle = middle, wait = 0, last = 0,
				h = table.create(n, 0), v = table.create(n, 0), o = table.create(n, 0), q = table.create(n, 0),
				sunk = table.create(n, 0), sea = table.create(n, 0), wx = table.create(n, 0), wz = table.create(n, 0),
			})
		end
	end
	-- what never changes: the shape of the plank at each column
	local z, low, wide, flare = {}, {}, {}, {}
	for i = 1, n do
		local k = (i - 1) / (n - 1)
		z[i], low[i] = line.bow + long * k, at(line.low, k)
		local grow = (at(line.low, k + 0.06) - at(line.low, k - 0.06)) / ((min(k + 0.06, 1) - max(k - 0.06, 0)) * long) -- how bluntly she opens the water there
		wide[i] = max(grow, 0) / sqrt(1 + grow * grow)
		flare[i] = clamp((at(line.high, k) - low[i]) / line.up, 0, 1)
	end
	wide[1] = max(wide[1], wide[2])
	-- the faces: every sheet a strip of quads, every stream a narrow one
	local faces, corners = {}, 0
	local function strip(across: number, down: number)
		for j = 0, down - 2 do
			for i = 1, across - 1 do
				local a = corners + j * across + i
				table.insert(faces, { a, a + 1, a + across })
				table.insert(faces, { a + 1, a + across + 1, a + across })
			end
		end
		corners += across * down
	end
	for _ = 1, #sides * layers do
		strip(n, rows)
	end
	for _ = 1, #C.Scuppers * 2 do
		strip(2, 4)
	end
	local zero = table.create(corners, 0)
	return setmetatable({
		id = id, hull = hull, line = line, n = n, rows = rows, layers = layers, gap = long / (n - 1), most = C.Most[1] + C.Most[2] * hull.length,
		sides = sides, z = z, low = low, wide = wide, flare = flare, faces = faces, corners = corners,
		x = table.clone(zero), y = table.clone(zero), z3 = table.clone(zero), u = table.clone(zero), v = table.clone(zero), a = zero,
		size = sqrt(hull.length / 100), eager = (100 / hull.length) ^ C.Small, from = C.From * sqrt(hull.length / 100),
		run = 0, slip = 0, wash = 0, port = 0, star = 0, busy = false, first = true, s = nil :: any, t = 0, events = {} :: { any },
	}, ShipSplash)
end

-- One step. s: the ship as drawn (a ShipSim state, or its pose with u), height(x, z) of the sea now.
function ShipSplash.step(self: any, s: any, height: (number, number) -> number, t: number, dt: number)
	self.s, self.t = s, t
	table.clear(self.events)
	local n, line = self.n, self.line
	local fall, went = C.Fall, max(s.u, 0) * C.Run * dt
	self.run += went
	self.slip += went / self.gap
	local moves = min(floor(self.slip), n)
	self.slip -= floor(self.slip)
	local deck, over = self.hull.deck - line.y, 0
	local alive = false
	for q, side in self.sides :: { Side } do
		local h, v, o, w = side.h, side.v, side.o, side.q
		-- what was thrown runs off aft: whole columns move on, lay() draws the part of a step between
		for _ = 1, moves do
			for _, list in { h, v, o, w } do
				table.move(list, 1, n - 1, 2)
				list[1] = 0
			end
		end
		local landed, best, bestAt = 0, 0, 0
		for i = 1, n do
			local px = side.middle + side.turn * self.low[i]
			local wx, wy, wz = ShipSim.toWorld(s, px, line.y, self.z[i])
			local sea = height(wx, wz)
			local sunk = sea - wy
			local into = self.first and 0 or clamp((sunk - side.sunk[i]) / dt, -60, 60) -- the plank goes down into the sea, or the sea comes up at it
			side.sunk[i], side.wx[i], side.wz[i] = sunk, wx, wz
			side.sea[i] = min(sea, wy + deck) -- the drawn sea is pressed down under her rail, and the sheets stand on what is drawn
			over = max(over, sunk - deck)
			-- fall
			if h[i] > 0 or v[i] > 0 then
				v[i] -= fall * dt
				h[i] += v[i] * dt
				o[i] += w[i] * dt
				if h[i] <= 0 then
					landed += max(-v[i], 0)
					h[i], v[i], o[i], w[i] = 0, 0, 0, 0
				end
			end
			-- throw
			if sunk > -0.4 * self.hull.draft and sunk < deck + self.hull.draft then
				local gust = 0.72 + 0.6 * noise(i * 0.55 + q * 9, t * 1.7, q * 3.1) -- no two hands of water alike
				local push = (max(into, 0) * C.Drop * (C.Flare + self.flare[i]) * self.eager + max(s.u, 0) * self.wide[i] * C.Cut) * gust
				local throw = min(push, self.most)
				if throw > self.from and v[i] < throw and h[i] < throw * throw / (2 * fall) then
					v[i] = throw
					w[i] = max(w[i], throw * C.Out * (0.6 + 0.6 * self.flare[i]))
					if throw > best then
						best, bestAt = throw, i
					end
				end
			end
			alive = alive or h[i] > 0.05
		end
		side.wait = max(side.wait - dt, 0)
		-- a hard throw tears into drops and mist, at the strike and a little further aft; a harder one doesn't wait for the last
		if best > C.Burst * self.size and (side.wait <= 0 or best > side.last * 1.35) then
			side.wait, side.last = C.Again, best
			local ox, oz = cos(s.yaw) * side.turn, -sin(s.yaw) * side.turn
			local way, off = max(s.u, 0) * C.Carry, self.hull.beam * 0.08
			for _, on in C.Along do
				local p = min(bestAt + floor(on * n + 0.5), n)
				local up = v[p]
				if up > C.Burst * self.size * 0.6 then
					local vx, vz = ox * up * C.Wide - sin(s.yaw) * way, oz * up * C.Wide - cos(s.yaw) * way
					table.insert(self.events, { x = side.wx[p] + ox * off, y = side.sea[p], z = side.wz[p] + oz * off, vx = vx, vy = up, vz = vz, speed = sqrt(vx * vx + up * up + vz * vz), share = up / self.most, mist = up > C.Mist * self.size })
				end
			end
		end
		local hit = clamp(landed / (n * 2.2), 0, 1)
		if side.turn > 0 then
			self.star = max(self.star * exp(-dt / 0.9), hit)
		else
			self.port = max(self.port * exp(-dt / 0.9), hit)
		end
	end
	-- green water over the rail fills the deck, and it pours off again
	self.wash = max(self.wash - dt / C.Drain, clamp((over - self.hull.beam * 0.05) / (self.hull.beam * 0.2) + max((s.dig or 0) - 0.5, 0), 0, 1))
	self.busy, self.first = alive or self.wash > 0.02, false
end

-- Where every corner of the sheets and streams stands now, in world studs; u, v on the torn picture (v 1 at the foot), a = how solid.
function ShipSplash.lay(self: any)
	local n, rows, s = self.n, self.rows, self.s
	local X, Y, Z, U, V, A = self.x, self.y, self.z3, self.u, self.v, self.a
	local c = 0
	local rx, rz, fx, fz = cos(s.yaw), -sin(s.yaw), -sin(s.yaw), -cos(s.yaw)
	local tile = 1 / (C.Tile * self.hull.length)
	local lap, slip, size = 1 / sin(1.75), self.slip, self.size
	for layer = 1, self.layers do
		local far = layer - 1 -- the second sheet stands further out, lower and thinner
		for q, side in self.sides :: { Side } do
			for j = 0, rows - 1 do
				local k = j / (rows - 1)
				local up, lean = sin(k * 1.75) * lap, k * sqrt(k) * C.Lean
				for i = 1, n do
					c += 1
					local before = max(i - 1, 1)
					local h = (side.h[i] + (side.h[before] - side.h[i]) * slip) * (1 - 0.3 * far)
					local o = side.o[i] + (side.o[before] - side.o[i]) * slip
					local out = (o * (0.35 + 0.65 * k) + h * lean + far * (0.5 + 0.1 * h) * (0.4 + k)) * side.turn
					X[c] = side.wx[i] + rx * out - fx * h * 0.35 * k
					Y[c] = side.sea[i] - 0.5 + (h + 0.5) * up
					Z[c] = side.wz[i] + rz * out - fz * h * 0.35 * k
					U[c] = (self.z[i] - self.run) * tile * (1 + 0.27 * far) + 0.37 * far + 0.21 * q
					V[c] = 1 - k
					A[c] = clamp((h - 0.15 * size) / (0.9 * size), 0, 1) * (1 - 0.25 * far) * (i == 1 and 0 or min((n - i) / (n * C.Thin), 1)) * (j == 0 and 0.2 or 1) -- the foot melts into the foam
				end
			end
		end
	end
	local wide = C.Stream * self.hull.length / 100
	for turn = -1, 1, 2 do
		for p, along in C.Scuppers do
			local k = clamp(along + 0.5, 0, 1)
			local mid = self.line.x
			local px, pz = turn * (mid + at(self.line.high, k)), self.line.bow + (self.line.stern - self.line.bow) * k
			local lower = 1 + clamp(-(s.roll or 0) * turn * 3, -0.8, 0.6) -- more on the side she leans to
			local flow = clamp(self.wash * lower * (0.75 + 0.5 * noise(p * 3.3, self.t * 1.1, turn)), 0, 1)
			local x, y, z = ShipSim.toWorld(s, px, self.hull.deck, pz)
			local below = self.sides[turn < 0 and 1 or 2] -- it ends where the sea stands beside her there
			local drop = max(y - at(below.sea, k) + 0.3, 0.3)
			for j = 0, 3 do
				local d = j / 3
				local out = turn * sqrt(d) * drop * 0.28 * flow
				for e = -1, 1, 2 do
					c += 1
					local w = wide * (0.5 + 0.5 * flow) * (1 + 0.5 * d) * e / 2
					X[c], Y[c], Z[c] = x + rx * out + fx * w, y - drop * d, z + rz * out + fz * w
					U[c], V[c] = p * 0.23 + turn * 0.11 + e * 0.035, 0.62 + 0.3 * d -- the solid foot of the picture
					A[c] = flow > 0.06 and drop > 0.8 and flow * (0.85 - 0.35 * d) or 0
				end
			end
		end
	end
end

-- The torn water itself, white on nothing: solid and streaked at the foot, fingers and loose drops above. Repeats sideways.
function ShipSplash.paint(w: number, h: number): buffer
	local out = buffer.create(w * h * 4)
	local function roll(n: number, q: number): number
		local a = sin(n * 12.98 + q * 78.2) * 43758.5
		return a - floor(a)
	end
	local function grain(x: number, y: number, wrap: number, q: number): number
		local X, Y = floor(x), floor(y)
		local f, e = x - X, y - Y
		local u, v = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
		local x0, x1 = X % wrap, (X + 1) % wrap
		local a, b = roll(x0 + 37 * Y, q), roll(x1 + 37 * Y, q)
		local c, d = roll(x0 + 37 * (Y + 1), q), roll(x1 + 37 * (Y + 1), q)
		return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
	end
	for y = 0, h - 1 do
		local v = 1 - y / h
		for x = 0, w - 1 do
			local lean = x / w + 0.05 * v
			local n = 0.36 * grain(lean * 14, v * 3, 14, 3) + 0.34 * grain(lean * 42, v * 11, 42, 4) + 0.3 * grain(lean * 110, v * 34, 110, 5)
			local torn = n - 0.02 - 0.58 * v
			local drop = grain(x / w * 128, v * 32, 128, 9)
			local a = max(clamp(torn * 11, 0, 1), drop > 0.8 and torn > -0.16 and clamp((drop - 0.8) * 14, 0, 1) or 0)
			a *= 0.8 + 0.2 * grain(lean * 90, v * 3, 90, 6)
			local shade = 222 + 33 * clamp(0.5 + 1.1 * (grain(lean * 30, v * 8, 30, 8) - 0.5) + 1.1 * (grain(lean * 110, v * 30, 110, 7) - 0.5), 0, 1)
			local i = (y * w + x) * 4
			buffer.writeu8(out, i, floor(shade - 8))
			buffer.writeu8(out, i + 1, floor(shade))
			buffer.writeu8(out, i + 2, floor(shade))
			buffer.writeu8(out, i + 3, floor(255 * a))
		end
	end
	return out
end

return ShipSplash
