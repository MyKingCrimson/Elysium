--!strict
-- Purpose: the water one hull throws up: the burst where her bow strikes, torn sheets that run off aft from there, clusters of drops, a veil of mist, water off a flooded deck and off a lifted bow. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Splash), ShipSim; the sea's height is passed in.
-- Public: ShipSplash.new(hullId, level) -> splash; splash:step(state, height, t, dt) (then .port, .star 0..1 = water fallen back on each side, .fore = how far forward of her middle the hull touches the sea, .events, .busy); splash:dip(x, y, z, power) = a blade goes in; splash:lay(eyeX, eyeY, eyeZ) fills .x .y .z3 .u .v .a, corner by corner; .windX .windZ; .faces; ShipSplash.paint(w, h) -> buffer.

local ShipConfig = require("./ShipConfig") :: any
local ShipSim = require("./ShipSim")
-- the numbers it had in the game before ShipWash replaced it there; only the films of the whirlpool ride still use it
ShipConfig.Splash = {
	-- By quality: hulls at once, how finely their sheets are cut, clusters of drops and veils of mist per hull. The lowest keeps the burst at the bow and one plain sheet: they carry the weight.
	Ships = { [0] = 1, 1, 2, 4 }, Columns = { [0] = 9, 12, 17, 24 }, Rows = { [0] = 3, 3, 4, 5 }, Layers = { [0] = 1, 1, 2, 2 }, Clusters = { [0] = 0, 10, 24, 44 }, Veils = { [0] = 0, 1, 2, 2 },
	Range = 620, Every = 1 / 30, -- studs from the eye, seconds between two steps
	Fall = 46, Hang = 0.9, -- studs/s2 with which thrown water comes down; on a hull of 100 studs or more that much slower, so it hangs about half a second longer
	Small = 0.35, -- a small hull is all bow: hulls under 100 studs throw harder for their size, by this power
	Cut = 0.66, Drop = 0.85, Flare = 0.55, -- how hard the bow parting the sea, and the side falling into it, push water up; the share a side without flare still pushes
	From = 2.4, -- less than this only laps at the planks of a hull of 100 studs
	Most = { 9, 0.33 }, -- fastest throw: so much, and so much more for each stud of her length
	Run = 0.6, Thin = 0.35, -- share of her way with which the sheets run off aft, and the share of their length over which they fade out there
	Out = 0.42, Lean = 0.7, -- how far a sheet stands off the hull as it rises
	Tile = 0.62, -- length of the torn picture in lengths of the ship
	-- the burst at the bow: the share of her length that counts as bow, how hard it pushes, against the fastest throw at most, from which speed, seconds until the next, share of her way it keeps, how far it opens, its length, hulls longer than Over take water over the bow
	Crown = { Bow = 0.16, Push = 0.85, Most = 0.95, From = 11, Again = 1.1, Carry = 0.95, Out = 0.7, Wide = 0.2, Over = 90, Tile = 0.55, Columns = { [0] = 5, 6, 9, 12 }, Rows = { [0] = 3, 3, 4, 5 }, Leaves = { [0] = 1, 1, 2, 2 } },
	Burst = 9, Mist = 13, Again = 0.45, -- a throw as hard as this tears into drops, into mist; seconds until the next from the same side
	Drain = 3.6, Scuppers = { -0.3, -0.12, 0.08, 0.27 }, Stream = 1.5, -- seconds a flooded deck runs dry, where along the hull, and how wide each stream is for a hull of 100 studs
	Drips = { 0.03, 0.1, 0.18, 0.28 }, Drip = 1.8, Fringe = 0.06, -- where a lifted bow streams (shares of her length from the stem), for how many seconds, how far down before it is torn to drops
	Picture = { 512, 256 },
	Along = { 0, 0.1, 0.2 }, Wide = 0.8, Patch = 7, Carry = 0.85, -- where along the hull a strike tears (shares of her length aft of it), how far outwards against upwards, how wide the place is on 100 studs, share of her way the water keeps
	Tear = 0.2, -- share of the clusters one hard tear takes
	Drops = { Size = 1.7, Life = 1.5, Fall = 46 }, Blade = 0.8, -- clusters: half their width on a hull of 100 studs, seconds, studs/s2; how large at an oar's blade
	Haze = { Long = 20, Tall = 17, Life = 2.4, Clear = 0.5, Shear = 0.35 }, -- the veil: half its length and its height on a hull of 100 studs, seconds, how dense at most, how much faster its top blows away
}
local C = ShipConfig.Splash
local clamp, max, min, sin, cos, floor, ceil, sqrt, exp, noise = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.ceil, math.sqrt, math.exp, math.noise

type Side = {
	turn: number, middle: number, -- +1 starboard, -1 port; where her keel lies
	h: { number }, v: { number }, o: { number }, q: { number }, -- of each column of water: height, its speed, how far out it stands, how fast it goes there
	sunk: { number }, sea: { number }, wx: { number }, wz: { number }, -- how deep the plank there lies, the surface beside it, and where that is
	wait: number, last: number, -- until the next burst of drops, and how hard the last one was
	soak: { number }, -- how much water still runs off the lifted bow at each of her drips
}
-- The burst at the bow: where it was thrown, how long ago, how fast upwards, how hard (0..1).
type Crown = { x: number, y: number, z: number, vx: number, vz: number, age: number, up: number, share: number }
-- A cluster of drops: place, way, size, how drawn out, age, how long it lives, which picture.
type Cluster = { x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, long: number, age: number, life: number, cell: number }
-- A veil of mist: its middle, its way, half length, height, age, how dense, where on the picture.
type Veil = { x: number, y: number, z: number, vx: number, vy: number, vz: number, ax: number, az: number, long: number, tall: number, age: number, share: number, u: number }

local function roll(n: number, q: number): number
	local a = sin(n * 12.98 + q * 78.2) * 43758.5
	return a - floor(a)
end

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
				turn = turn, middle = middle, wait = 0, last = 0, soak = table.create(#C.Drips, 0),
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
	for _ = 1, #C.Scuppers * 2 + #C.Drips * #sides do
		strip(2, 4)
	end
	local fan, tall, leaves = C.Crown.Columns[level], C.Crown.Rows[level], C.Crown.Leaves[level]
	for _ = 1, 2 * leaves do
		strip(fan, tall)
	end
	for _ = 1, C.Clusters[level] do
		strip(2, 2)
	end
	for _ = 1, C.Veils[level] do
		strip(6, 3)
	end
	-- the longer the hull, the longer her water hangs: it falls slower and is thrown as high as before
	local hang = 1 + C.Hang * clamp((hull.length - 60) / 40, 0, 1)
	local crowns: { Crown }, clusters: { Cluster }, veils: { Veil } = {}, {}, {}
	for i = 1, 2 do
		crowns[i] = { x = 0, y = 0, z = 0, vx = 0, vz = 0, age = 99, up = 0, share = 0 }
	end
	for i = 1, C.Clusters[level] do
		clusters[i] = { x = 0, y = 0, z = 0, vx = 0, vy = 0, vz = 0, size = 0, long = 1, age = 9, life = 0, cell = 0 }
	end
	for i = 1, C.Veils[level] do
		veils[i] = { x = 0, y = 0, z = 0, vx = 0, vy = 0, vz = 0, ax = 0, az = 0, long = 0, tall = 0, age = 99, share = 0, u = 0 }
	end
	local zero = table.create(corners, 0)
	return setmetatable({
		id = id, hull = hull, line = line, n = n, rows = rows, layers = layers, gap = long / (n - 1), most = C.Most[1] + C.Most[2] * hull.length,
		sides = sides, z = z, low = low, wide = wide, flare = flare, faces = faces, corners = corners,
		x = table.clone(zero), y = table.clone(zero), z3 = table.clone(zero), u = table.clone(zero), v = table.clone(zero), a = zero,
		size = sqrt(hull.length / 100), big = (hull.length / 100) ^ 0.9, eager = (100 / hull.length) ^ C.Small, from = C.From * sqrt(hull.length / 100),
		fan = fan, tall = tall, leaves = leaves, crowns = crowns, clusters = clusters, veils = veils, nextCluster = 0, nextVeil = 0, count = 0,
		fall = C.Fall / hang, slow = sqrt(1 / hang), ease = 0, fore = 0, windX = 0, windZ = 0,
		run = 0, slip = 0, wash = 0, port = 0, star = 0, busy = false, first = true, s = nil :: any, t = 0, events = {} :: { any },
	}, ShipSplash)
end

-- One cluster of drops leaves (x, y, z); the oldest gives way.
local function fling(self: any, x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, life: number)
	local n = #self.clusters
	if n == 0 then
		return
	end
	self.nextCluster = self.nextCluster % n + 1
	self.count += 1
	local c: Cluster, k = self.clusters[self.nextCluster], self.count
	local small = roll(k, 1)
	c.x, c.y, c.z, c.vx, c.vy, c.vz = x, y, z, vx, vy, vz
	c.size, c.long = size * (0.45 + 1.5 * small * small), 0.9 + 0.9 * roll(k, 2) -- a few large ones among many small
	c.age, c.life, c.cell = 0, life * (0.7 + 0.6 * roll(k, 3)), floor(roll(k, 4) * 8)
	self.busy = true
end

-- Drops and, if it was hard, mist from one place along a sheet.
local function tear(self: any, e: any, s: any)
	local many = ceil(#self.clusters * C.Tear * (0.35 + 0.65 * e.share))
	local ax, az = -sin(s.yaw), -cos(s.yaw)
	local reach = C.Patch * self.big
	for i = 1, many do
		local k = self.count + 1
		local along, share = (roll(k, 5) - 0.7) * reach * 2, 0.5 + 0.75 * roll(k, 6)
		fling(self, e.x + ax * along, e.y + 0.5 + roll(k, 7) * e.vy * 0.12, e.z + az * along, e.vx * share * (0.7 + 0.9 * roll(k, 8)), e.vy * share * self.slow, e.vz * share * (0.7 + 0.9 * roll(k, 8)), C.Drops.Size * self.big, C.Drops.Life / self.slow)
	end
	local n = #self.veils
	if e.mist and n > 0 then
		self.nextVeil = self.nextVeil % n + 1
		local w: Veil = self.veils[self.nextVeil]
		if w.age > C.Haze.Life * 0.45 then -- one veil at a time from each side, never a string of puffs
			w.x, w.y, w.z, w.vx, w.vy, w.vz = e.x, e.y + e.vy * 0.25, e.z, e.vx * 0.35, e.vy * 0.32, e.vz * 0.35
			w.ax, w.az, w.long, w.tall = ax, az, C.Haze.Long * self.big, C.Haze.Tall * self.big * (0.7 + 0.5 * e.share)
			w.age, w.share, w.u = 0, e.share, roll(self.count, 9)
		end
	end
end

-- An oar's blade goes in, or drips on its way back (power 0..1).
function ShipSplash.dip(self: any, x: number, y: number, z: number, power: number)
	for i = 1, power > 0.5 and 3 or 1 do
		local k = self.count + 1
		fling(self, x + roll(k, 5) - 0.5, y + 0.2, z + roll(k, 6) - 0.5, (roll(k, 7) - 0.5) * 5, (6 + 6 * roll(k, 8)) * power, (roll(k, 9) - 0.5) * 5, C.Blade, 0.55)
	end
end

-- One step. s: the ship as drawn (a ShipSim state, or its pose with u), height(x, z) of the sea now.
function ShipSplash.step(self: any, s: any, height: (number, number) -> number, t: number, dt: number)
	self.s, self.t = s, t
	table.clear(self.events)
	local n, line = self.n, self.line
	local fall, went = self.fall, max(s.u, 0) * C.Run * dt
	self.run += went
	self.slip += went / self.gap
	local moves = min(floor(self.slip), n)
	self.slip -= floor(self.slip)
	local deck, over = self.hull.deck - line.y, 0
	local alive = false
	local fore = -math.huge
	local head = max(2, floor(n * C.Crown.Bow))
	self.ease = max(self.ease - dt, 0)
	for q, side in self.sides :: { Side } do
		local h, v, o, w = side.h, side.v, side.o, side.q
		-- what was thrown runs off aft: whole columns move on, lay() draws the part of a step between
		for _ = 1, moves do
			for _, list in { h, v, o, w } do
				table.move(list, 1, n - 1, 2)
				list[1] = 0
			end
		end
		local landed, best, bestAt, strike = 0, 0, 0, 0
		for i = 1, n do
			local px = side.middle + side.turn * self.low[i]
			local wx, wy, wz = ShipSim.toWorld(s, px, line.y, self.z[i])
			local sea = height(wx, wz)
			local sunk = sea - wy
			local into = self.first and 0 or clamp((sunk - side.sunk[i]) / dt, -60, 60) -- the plank goes down into the sea, or the sea comes up at it
			side.sunk[i], side.wx[i], side.wz[i] = sunk, wx, wz
			side.sea[i] = min(sea, wy + deck) -- the drawn sea is pressed down under her rail, and the sheets stand on what is drawn
			over = max(over, sunk - deck)
			if sunk > -0.15 * self.hull.draft then
				fore = max(fore, -self.z[i])
			end
			if i <= head then
				strike = max(strike, into)
			end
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
				if throw > self.from and v[i] < throw * self.slow and h[i] < throw * throw / (2 * C.Fall) then
					v[i] = throw * self.slow
					w[i] = max(w[i], throw * self.slow * C.Out * (0.6 + 0.6 * self.flare[i]))
					if throw > best then
						best, bestAt = throw, i
					end
				end
			end
			alive = alive or h[i] > 0.05
		end
		side.wait = max(side.wait - dt, 0)
		-- the bow takes the blow: a thick burst up and out on this side of her, and the sheet starts from there
		local blow = min(strike * C.Crown.Push * self.eager, self.most * C.Crown.Most)
		local crown: Crown = self.crowns[side.turn < 0 and 1 or 2]
		if blow > C.Crown.From * self.size and (crown.age > C.Crown.Again or blow > crown.up * 1.4) and (side.middle == 0 or side.middle * side.turn > 0) then
			local share = clamp(blow / (self.most * C.Crown.Most), 0, 1)
			crown.x, crown.z, crown.y = side.wx[2], side.wz[2], side.sea[2]
			local way = max(s.u, 0) * C.Crown.Carry
			crown.vx, crown.vz = -sin(s.yaw) * way, -cos(s.yaw) * way
			crown.age, crown.up, crown.share = 0, blow, share
			for i = 1, min(head * 2, n) do
				local push = blow * self.slow * (0.95 - 0.35 * (i - 1) / (head * 2))
				v[i], w[i] = max(v[i], push), max(w[i], push * C.Out)
			end
			best, bestAt = max(best, blow), 1
			if share > 0.45 and self.hull.length > C.Crown.Over then -- some of it comes in over the bow
				self.wash = max(self.wash, share * 0.8)
			end
		end
		crown.age += dt
		crown.x += crown.vx * dt
		crown.z += crown.vz * dt
		if crown.age < 4 then
			crown.y = height(crown.x, crown.z) -- it stands on the sea as it is now, not where the wave was
		end
		alive = alive or crown.age * self.fall < 2.2 * crown.up * self.slow
		-- a bow that was under and is lifted out streams
		for p, along in C.Drips do
			local i = clamp(floor(along * (n - 1) + 1.5), 1, n)
			side.soak[p] = side.sunk[i] > 0 and 1 or max(side.soak[p] - dt / C.Drip, 0)
			alive = alive or side.soak[p] > 0.05 and side.sunk[i] < -1
		end
		-- a hard throw tears into drops and mist, at the strike and a little further aft; a harder one doesn't wait for the last
		if best > C.Burst * self.size and (side.wait <= 0 or best > side.last * 1.35) then
			side.wait, side.last = C.Again, best
			local ox, oz = cos(s.yaw) * side.turn, -sin(s.yaw) * side.turn
			local way, off = max(s.u, 0) * C.Carry, self.hull.beam * 0.08
			for _, on in C.Along do
				local p = min(bestAt + floor(on * n + 0.5), n)
				local up = v[p] / self.slow
				if up > C.Burst * self.size * 0.6 then
					local vx, vz = ox * up * C.Wide - sin(s.yaw) * way, oz * up * C.Wide - cos(s.yaw) * way
					local e = { x = side.wx[p] + ox * off, y = side.sea[p], z = side.wz[p] + oz * off, vx = vx, vy = up, vz = vz, speed = sqrt(vx * vx + up * up + vz * vz), share = min(up / self.most, 1), mist = up > C.Mist * self.size and on == C.Along[1] }
					table.insert(self.events, e)
					tear(self, e, s)
				end
			end
		end
		local hit = clamp(landed / (n * 2.2), 0, 1) * clamp(fore / (line.stern - line.bow) * 2 + 0.4, 0, 1) -- with her bow in the air it falls astern, into her wake
		if side.turn > 0 then
			self.star = max(self.star * exp(-dt / 0.9), hit)
		else
			self.port = max(self.port * exp(-dt / 0.9), hit)
		end
	end
	-- green water over the rail fills the deck, and it pours off again
	self.wash = max(self.wash - dt / C.Drain, clamp((over - self.hull.beam * 0.05) / (self.hull.beam * 0.2) + max((s.dig or 0) - 0.5, 0), 0, 1))
	self.fore = fore
	local low = s.y - self.hull.beam
	for _, c: Cluster in self.clusters do
		if c.age < c.life then
			c.age += dt
			c.vy -= C.Drops.Fall * dt
			c.x += (c.vx + self.windX * 0.25 * c.age) * dt
			c.y += c.vy * dt
			c.z += (c.vz + self.windZ * 0.25 * c.age) * dt
			if c.y < low then
				c.age = c.life
			end
			alive = true
		end
	end
	for _, w: Veil in self.veils do
		if w.age < C.Haze.Life then
			w.age += dt
			local keep = exp(-1.6 * dt)
			w.vx = self.windX + (w.vx - self.windX) * keep
			w.vz = self.windZ + (w.vz - self.windZ) * keep
			w.vy = -1.5 + (w.vy + 1.5) * keep
			w.x += w.vx * dt
			w.y += w.vy * dt
			w.z += w.vz * dt
			alive = true
		end
	end
	self.busy, self.first = alive or self.wash > 0.02, false
end

-- Where every corner of the sheets and streams stands now, in world studs; u, v on the torn picture (v 1 at the foot), a = how solid.
function ShipSplash.lay(self: any, ex: number, ey: number, ez: number)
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
					V[c] = 0.49 * (1 - k)
					A[c] = clamp((h - 0.15 * size) / (0.9 * size), 0, 1) * (1 - 0.25 * far) * (i == 1 and 0.6 or min((n - i) / (n * C.Thin), 1)) * (j == 0 and 0.2 or 1) -- the foot melts into the foam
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
					U[c], V[c] = p * 0.23 + turn * 0.11 + e * 0.035, 0.31 + 0.15 * d -- the solid foot of the picture
					A[c] = flow > 0.06 and drop > 0.8 and flow * (0.85 - 0.35 * d) or 0
				end
			end
		end
	end
	local long = self.hull.length
	for _, side in self.sides :: { Side } do -- off the lifted bow
		for p, along in C.Drips do
			local i = clamp(floor(along * (n - 1) + 1.5), 1, n)
			local high, soak = -side.sunk[i], side.soak[p]
			local drop = min(high, long * C.Fringe) -- torn to nothing before it reaches the sea from high up
			local flow = drop > 1 and soak * (0.6 + 0.6 * noise(p * 2.7, self.t * 1.3, side.turn * 3.1)) or 0
			flow = clamp(flow, 0, 1)
			for j = 0, 3 do
				local d = j / 3
				for e = -1, 1, 2 do
					c += 1
					local w = wide * 1.6 * (0.35 + 0.65 * soak) * (1 + 0.7 * d) * e / 2
					local out = side.turn * (0.3 + 0.10 * drop * d)
					X[c], Y[c], Z[c] = side.wx[i] + rx * out + fx * (w - drop * 0.12 * d), side.sea[i] + high - drop * d * d, side.wz[i] + rz * out + fz * (w - drop * 0.12 * d)
					U[c], V[c] = p * 0.31 + side.turn * 0.17 + e * 0.04, 0.2 + 0.27 * (1 - d)
					A[c] = flow * (j == 0 and 0.25 or j == 3 and 0 or 0.8 - 0.4 * d)
				end
			end
		end
	end
	-- the burst at the bow: leaves that open like a hand, the inner one steeper, on a long ship falling in over her bow
	local fan, tall = self.fan, self.tall
	local g = self.fall
	for q, crown: Crown in self.crowns do
		local turn = q == 1 and -1 or 1
		local age, up = crown.age, crown.up * self.slow
		if age * g > 3 * up then -- long down: its corners wait at the ship
			crown.x, crown.y, crown.z = s.x, s.y, s.z
		end
		local base = long * C.Crown.Wide
		local gone = clamp(2.1 - age * g / max(up, 1), 0, 1) -- torn to nothing while it falls: it never lies down flat on the sea
		local reach = min(age, 1.2 * up / g)
		for leaf = 1, self.leaves do
			local inner = leaf == 2
			local inboard = inner and long > C.Crown.Over
			for j = 0, tall - 1 do
				local k = j / (tall - 1)
				for i = 1, fan do
					c += 1
					local a = (i - 1) / (fan - 1)
					local hand = (0.86 + 0.5 * noise(a * 2.6 + leaf * 3.7, crown.share * 40 + q * 5.1, 0.5)) * (1 - 0.45 * a * a) * (inner and 1.1 or 1)
					local rise = up * hand
					local h = max(rise * age - g * age * age / 2, 0)
					local face = 0.6 - 1.5 * a -- from ahead of the stem to a little aft of square
					local out = (0.6 + rise * reach * C.Crown.Out * (inboard and -0.35 or inner and 0.45 or 1) * k) * turn
					local along = -a * base + sin(face) * rise * reach * C.Crown.Out * 0.7 * k
					X[c] = crown.x + rx * out + fx * along
					Y[c] = crown.y - 0.6 + (h + 0.6) * sin(k * 1.6) * 1.0004
					Z[c] = crown.z + rz * out + fz * along
					U[c], V[c] = a * C.Crown.Tile + 0.33 * leaf + 0.5 * q, 0.49 * (1 - k)
					A[c] = clamp(h / (1.2 * size), 0, 1) * (1 - 0.35 * k * clamp(age * g / max(up, 1), 0, 1)) * gone * clamp(age * 14, 0, 1) * (i == fan and 0 or i == 1 and 0.7 or 1) * (j == 0 and 0.35 or 1)
				end
			end
		end
	end
	-- clusters of drops, drawn out along the way they fly and turned to the eye
	for _, d: Cluster in self.clusters do
		local left = 1 - d.age / max(d.life, 0.01)
		if left <= 0 then
			d.x, d.y, d.z = s.x, s.y, s.z
		end
		local px, py, pz = 0, 0, 0
		local qx, qy, qz = 0, 0, 0
		if left > 0 then
			local speed = max(sqrt(d.vx * d.vx + d.vy * d.vy + d.vz * d.vz), 0.1)
			local tx, ty, tz = d.vx / speed, d.vy / speed, d.vz / speed
			local lx, ly, lz = ex - d.x, ey - d.y, ez - d.z
			local sx, sy, sz = ty * lz - tz * ly, tz * lx - tx * lz, tx * ly - ty * lx
			local len = max(sqrt(sx * sx + sy * sy + sz * sz), 0.1)
			local half = d.size * (1 + 0.5 * d.age)
			local drawn = half * d.long * (0.6 + 0.4 * min(speed / 25, 1))
			px, py, pz = sx / len * half, sy / len * half, sz / len * half
			qx, qy, qz = tx * drawn, ty * drawn, tz * drawn
		end
		local alpha = clamp(left * 3, 0, 1) * clamp(d.age * 20, 0, 1)
		for j = -1, 1, 2 do
			for e = -1, 1, 2 do
				c += 1
				X[c], Y[c], Z[c] = d.x + px * e - qx * j, d.y + py * e - qy * j, d.z + pz * e - qz * j
				U[c], V[c] = (d.cell + 0.5 + 0.46 * e) / 8, 0.625 + 0.115 * j
				A[c] = left > 0 and alpha or 0
			end
		end
	end
	-- one torn veil of mist, its top blown on faster than its foot
	for _, w: Veil in self.veils do
		local k = clamp(w.age / C.Haze.Life, 0, 1)
		if k >= 1 then
			w.x, w.y, w.z = s.x, s.y, s.z
		end
		local alpha = C.Haze.Clear * w.share * clamp(k * 6, 0, 1) * (1 - k) * (1 - k)
		local grow = 0.6 + 1.1 * sqrt(k)
		for j = 0, 2 do
			for i = 0, 5 do
				c += 1
				local a = i / 5 * 2 - 1
				local trail = j / 2 * min(w.age, C.Haze.Life) * C.Haze.Shear
				local wave = 1 + 0.25 * noise(i * 0.7, w.age * 0.8 + w.u * 9, j)
				X[c] = w.x + w.ax * a * w.long * grow + self.windX * trail
				Y[c] = w.y + (j / 2 - 0.35 - 0.12 * a * a) * w.tall * grow * wave
				Z[c] = w.z + w.az * a * w.long * grow + self.windZ * trail
				U[c], V[c] = w.u + (a + 1) * 0.22, 0.985 - 0.22 * j / 2
				A[c] = alpha * (1 - a * a) * (j == 1 and 1 or 0.45)
			end
		end
	end
end

-- White on nothing, repeats sideways. Upper half: the torn water, solid and streaked at the foot, fingers and loose drops above. Third quarter: eight clusters of drops. Last quarter: the veil of mist.
function ShipSplash.paint(w: number, h: number): buffer
	local out = buffer.create(w * h * 4)
	local half, cell = h / 2, w / 8
	local function grain(x: number, y: number, wrap: number, q: number): number
		local X, Y = floor(x), floor(y)
		local f, e = x - X, y - Y
		local u, v = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
		local x0, x1 = X % wrap, (X + 1) % wrap
		local a, b = roll(x0 + 37 * Y, q), roll(x1 + 37 * Y, q)
		local c, d = roll(x0 + 37 * (Y + 1), q), roll(x1 + 37 * (Y + 1), q)
		return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
	end
	for y = 0, half - 1 do
		local v = 1 - y / half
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
	-- clusters: one or two heavy drops among many fine ones, thicker towards the middle, flying a little apart
	for one = 0, 7 do
		for drop = 1, 34 do
			local n = one * 53 + drop
			local far, turn = roll(n, 21) ^ 0.8, roll(n, 22) * 6.283
			local wide = max(cell * (0.007 + 0.06 * roll(n, 23) ^ 5), 0.55)
			local long = wide * (1.3 + 1.9 * roll(n, 24) * (1 - far * 0.5))
			local ox, oy = cos(turn) * far, sin(turn) * far
			local mx, my = cell * (0.5 + 0.4 * ox), h / 8 + (h / 8 - long - 3) * oy
			local tilt = ox * 0.5 + (roll(n, 25) - 0.5) * 0.5
			local ct, st = cos(tilt), sin(tilt)
			local solid = 0.55 + 0.45 * roll(n, 26)
			local reach = ceil(long + 1)
			for y = max(floor(my) - reach, 1), min(floor(my) + reach, h / 4 - 2) do
				for x = max(floor(mx) - reach, 1), min(floor(mx) + reach, cell - 2) do
					local dx, dy = x - mx, y - my
					local down, across = (dy * ct + dx * st) / long, dx * ct - dy * st
					local a = clamp((1 - sqrt((across / (wide * (1 - 0.4 * down))) ^ 2 + down * down)) * 2.4, 0, 1) * solid
					local i = ((half + y) * w + one * cell + x) * 4
					if a * 255 > buffer.readu8(out, i + 3) then
						buffer.writeu8(out, i + 3, floor(a * 255))
					end
				end
			end
		end
	end
	for y = half, h - 1 do
		for x = 0, w - 1 do
			local i = (y * w + x) * 4
			buffer.writeu8(out, i, 243)
			buffer.writeu8(out, i + 1, 246)
			buffer.writeu8(out, i + 2, 246)
			if y >= h * 3 / 4 then -- the veil: fibres with holes, nowhere a round edge
				local v = (y - h * 3 / 4) / (h / 4)
				local lean = x / w + 0.10 * v
				local n = 0.5 * grain(lean * 10, v * 2.2, 10, 11) + 0.32 * grain(lean * 34, v * 5, 34, 12) + 0.18 * grain(lean * 96, v * 15, 96, 13)
				buffer.writeu8(out, i + 3, floor(255 * clamp((n - 0.40) * 3.4, 0, 1) * clamp(sin(v * 3.1416) * 1.6, 0, 1)))
			end
		end
	end
	return out
end

return ShipSplash
