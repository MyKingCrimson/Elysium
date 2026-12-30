--!strict
--!native
-- Purpose: decides what one screen shows of all the burning oil: which flames, how big, how bright, the flares far off, the strokes on the water, the lamps. Numbers only, so tests and films use the very same sums as the game.
-- Dependencies: OilConfig, OilField.
-- Public: new(level) -> look; look:step(dt, now, patches, view, height, whirlAt); then look.cards, look.flares, look.marks, look.lamps, look.shine; look.stats; shineAt(shine, x, y, z, nx, ny, nz) -> 0..1, the fires' light on a place of the water.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LOOK, PATCH, MARK, SHEETS = Config.Look, Config.Patch, Config.Look.Mark, Config.Sheets
-- math.noise repeats every 256 and rounds large numbers off, so the server clock is always folded to 256 before it goes in.
local sqrt, min, max, clamp, sin, cos, floor, noise, abs = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.floor, math.noise, math.abs
local TAU = 2 * math.pi
local SEATS = 40 -- numbers kept apart for the flames of one patch

-- x, y, z = the eye; fx, fy, fz = what the camera looks at; lx, lz = the level way it looks, one long; tan = tangent of half the field of view, wide = width over height of the screen.
export type View = { x: number, y: number, z: number, fx: number, fy: number, fz: number, lx: number, lz: number, ly: number, lh: number, tan: number, wide: number, hulls: { number }? }
-- One standing flame: its foot in the water at x, y, z; w, h in studs; clear 0..1 how much of it is there; frame counted from 0.
export type Card = { key: number, want: boolean, on: number, x: number, y: number, z: number, w: number, h: number, clear: number, frame: number, flip: boolean, pillar: boolean, dist: number, pull: number, turn: number, tilt: number, slope: number, sunk: number, cx: number, cy: number, cz: number }
export type Flare = { key: number, on: number, want: boolean, x: number, y: number, z: number, w: number, clear: number, pull: number }
-- A stroke on the water: middle, half its length as a vector, half its thickness as a vector.
export type Mark = { kind: number, born: number, life: number, x: number, y: number, z: number, ax: number, ay: number, az: number, bx: number, bz: number, up: number, open: number }
export type Lamp = { key: number, on: number, want: boolean, x: number, y: number, z: number, power: number }

local OilLook = {}
OilLook.__index = OilLook

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function rnd(a: number, b: number): number
	local v = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floor(v)
end

function OilLook.new(level: number): any
	local n = level + 1
	local cards, flares, marks, lamps = {}, {}, {}, {}
	for i = 1, LOOK.Flames[n] + LOOK.Pillars[n] do
		cards[i] = { key = 0, want = false, on = 0, x = 0, y = 0, z = 0, w = 0, h = 0, clear = 0, frame = 0, flip = false, pillar = false, dist = 0, pull = 0, turn = i, tilt = 0, slope = 0, sunk = 0, cx = 0, cy = 0, cz = 0 }
	end
	for i = 1, LOOK.Flares do
		flares[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, w = 0, clear = 0, pull = 0 }
	end
	for i = 1, LOOK.Marks[n] do
		-- the kinds are strewn through the list, so that every slice of it holds some of each
		local k = (i * 0.618034) % 1
		marks[i] = { kind = if k < MARK.Oil then 1 else 2, born = -1e9, life = 1, x = 0, y = 0, z = 0, ax = 0, ay = 0, az = 0, bx = 0, bz = 0, up = 0, open = 0 }
	end
	for i = 1, LOOK.Lamps[n] do
		lamps[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, power = 0 }
	end
	return setmetatable({
		n = n, cards = cards, flares = flares, marks = marks, lamps = lamps, due = 0, fit = 1, fitBig = 1, fitGlow = 1, tick = 0, turn = 0, seed = 0,
		shine = table.create(LOOK.Shine.Fires[n] * 5, 0) :: { number }, fires = LOOK.Shine.Fires[n], rows = {} :: { any }, burns = {} :: { any }, byId = {} :: { [number]: any }, stats = { flames = 0, area = 0 },
	}, OilLook)
end

-- What is known of one patch for this screen: its pools, its middle, its distance.
local function read(self: any, p: any, now: number, view: View, whirlAt: any): any
	local row = self.byId[p.id]
	if not row then
		row = { pools = {}, n = 0, x = 0, z = 0, near = false, id = p.id, dist = 0, far = 0 }
		self.byId[p.id] = row
	end
	row.patch, row.seen = p, now
	row.whirl = whirlAt(p.x, p.z)
	local pools = row.pools
	row.n = OilField.pools(p, now, row.whirl, pools)
	row.size, row.strong, row.flare = OilField.size(p, now), OilField.strength(p, now), OilField.flare(p, now)
	if row.n > 0 then
		local x, z = 0, 0
		for i = 0, row.n - 1 do
			x, z = x + pools[i * 4 + 1], z + pools[i * 4 + 2]
		end
		row.x, row.z = x / row.n, z / row.n
		row.dist = sqrt((row.x - view.x) ^ 2 + (row.z - view.z) ^ 2)
	end
	return row
end

-- Gives every wanted key a place in a fixed list. One that is no longer wanted fades first; its place is free only then.
local function seat(list: { any }, wanted: { [number]: any }, fill: (any, any) -> ())
	for _, c in list do
		local w = if c.key ~= 0 then wanted[c.key] else nil
		c.want = w ~= nil
		if w then
			fill(c, w)
			wanted[c.key] = nil
		elseif c.on <= 0 then
			c.key = 0
		end
	end
	local i = 1
	for key, w in wanted do
		while list[i] and list[i].key ~= 0 do
			i += 1
		end
		local c = list[i]
		if not c then
			return -- no place yet: asked again at the next choice
		end
		c.key, c.want, c.on = key, true, 0
		fill(c, w)
	end
end

-- Seat 0: one long burning wall over the whole patch, as long as the patch looks from the eye, so that patches in a line close up into one wall.
local function line(row: any, view: View): (number, number, number, number)
	local pools, ex, ez = row.pools, row.x - view.x, row.z - view.z
	local e = max(sqrt(ex * ex + ez * ez), 1)
	local px, pz, lo, hi, k = -ez / e, ex / e, math.huge, -math.huge, 0
	for i = 0, row.n - 1 do
		local at, r = (pools[i * 4 + 1] - row.x) * px + (pools[i * 4 + 2] - row.z) * pz, pools[i * 4 + 3]
		lo, hi, k = min(lo, at - r), max(hi, at + r), max(k, pools[i * 4 + 4])
	end
	local mid = (lo + hi) / 2
	return row.x + px * mid, row.z + pz * mid, (hi - lo) * LOOK.Line, k
end

-- Where the flame of one seat stands and how big it is: 1 to 6 stand on the pools round the patch, the rest are low ones between them.
local function place(row: any, s: number): (number, number, number, number)
	local pools, n = row.pools, row.n
	local i = if s <= 6 then s else (s - 6) % 7
	if i >= n then
		return 0, 0, 0, 0
	end
	local x, z, r, k = pools[i * 4 + 1], pools[i * 4 + 2], pools[i * 4 + 3], pools[i * 4 + 4]
	if s <= 6 then
		return x, z, r * LOOK.Wall * (0.8 + 0.4 * rnd(row.id, s + 20)), k
	end
	local a = rnd(row.id, s + 40) * TAU
	return x + cos(a) * r * 0.7, z + sin(a) * r * 0.7, r * LOOK.Small * (0.7 + 0.6 * rnd(row.id, s + 60)), k
end

-- 0 to 1: may a flame stand there as far as the ships go? Not on a hull (it pushes the oil aside), and low when it would hide a ship behind it.
local function off(view: View, dx: number, dz: number, w: number): number
	local hulls, least = view.hulls, 1
	if not hulls then
		return 1
	end
	local deep, side = dx * view.lx + dz * view.lz, dz * view.lx - dx * view.lz
	for i = 1, #hulls, 6 do
		local hx, hz, fx, fz, half, wide = hulls[i] - view.x, hulls[i + 1] - view.z, hulls[i + 2], hulls[i + 3], hulls[i + 4], hulls[i + 5]
		local ax, az = dx - hx, dz - hz
		local away = max(abs(ax * fx + az * fz) - half, abs(ax * fz - az * fx) - wide)
		least = min(least, smooth(away / (w * LOOK.HullRoom)))
		local far = hx * view.lx + hz * view.lz
		if deep > 1 and far > deep and far < LOOK.HideReach then
			-- both as they stand in the picture, in shares of the distance
			local gap = abs(side / deep - (hz * view.lx - hx * view.lz) / far) - w * 0.45 / deep - half * 0.5 / far
			least = min(least, LOOK.HideLow + (1 - LOOK.HideLow) * smooth(gap / LOOK.HideSoft))
		end
	end
	return least
end

-- Can a flame there be seen, or soon? A wide view, so that a turn of the camera finds most of them standing. Not one so close, or so near a ship, that it would lie sunk.
local function ahead(view: View, x: number, z: number, w: number): boolean
	local dx, dz = x - view.x, z - view.z
	local deep, side = dx * view.lx + dz * view.lz, abs(dz * view.lx - dx * view.lz)
	return deep > max(w, LOOK.EyeLeast) * LOOK.AheadDeep and side < deep * view.tan * view.wide * LOOK.AheadWide + LOOK.AheadFrom and off(view, dx, dz, w) > LOOK.AheadOff
end

local function choose(self: any, view: View)
	local rows = self.rows
	table.sort(rows, function(a, b)
		if a.dist == b.dist then
			return a.id < b.id
		end
		return a.dist < b.dist
	end)
	local n = self.n
	local flames, seats = LOOK.Flames[n], {}
	for i = 1, min(#rows, LOOK.Pillars[n]) do
		local row = rows[i]
		seats[row.id * SEATS] = { row = row, seat = 0 }
	end
	for i, row in rows do
		row.near = row.dist < (if row.near then LOOK.FlameOut else LOOK.FlameIn)
	end
	-- those that can be seen first, round by round, so that every fire near by gets some before one gets all; what is left stands ready behind the eye
	for pass = 1, 2 do
		for round = 1, 3 do
			for _, row in rows do
				if not row.near or flames <= 0 then
					break
				end
				local most = min(LOOK.Each[n], flames)
				for s = 1, 13 do
					local key = row.id * SEATS + s
					if most > 0 and not seats[key] then
						local x, z, w = place(row, s)
						if w > 0 and (pass == 2 or ahead(view, x, z, w)) then
							flames -= 1
							most -= 1
							seats[key] = { row = row, seat = s }
						end
					end
				end
			end
		end
	end
	seat(self.cards, seats, function(c: Card, w)
		c.pillar = w.seat == 0
		c.flip = rnd(w.row.id, w.seat) < 0.5
	end)
	local far = {}
	for i = 1, min(#rows, LOOK.Flares) do
		far[rows[i].id] = rows[i]
	end
	seat(self.flares, far, function() end)
	local lit = { [1] = true } -- key 1: the lamp between the eye and the fires; the others carry the id of their patch
	for i = 1, min(#rows, LOOK.Lamps[n] - 1) do
		if rows[i].dist < LOOK.LampReach then
			lit[rows[i].id + 1] = true
		end
	end
	if #rows == 0 then
		lit[1] = nil
	end
	seat(self.lamps, lit, function() end)
end

-- How much of an upright picture is there, from how deep in the view it is drawn (it is moved to the eye by the second number, see Toward):
-- it must be gone before the camera passes through it, or it would vanish in one frame.
local function depth(view: View, dx: number, dz: number, rise: number, w: number): (number, number)
	local whole = sqrt(dx * dx + dz * dz + rise * rise)
	local pull = min(w * LOOK.Toward, LOOK.TowardMost, whole * LOOK.TowardShare)
	local deep = ((dx * view.lx + dz * view.lz) * view.lh + rise * view.ly) * (1 - pull / max(whole, 1))
	return smooth((deep / max(w, LOOK.EyeLeast) - LOOK.EyeNear) / (LOOK.EyeFull - LOOK.EyeNear)), pull
end

local function flames(self: any, dt: number, now: number, view: View, height: any)
	local area, tick = 0, self.tick
	local screen = 4 * view.tan * view.tan * view.wide
	local most = LOOK.Area[self.n] * (1 - LOOK.Halos)
	local shown, big, small = 0, 0, 0
	for _, c in self.cards do
		c.clear = 0
		if c.key == 0 then
			continue
		end
		local id, s = c.key // SEATS, c.key % SEATS
		local row = self.byId[id]
		c.on = clamp(c.on + (if c.want and row then dt else -dt) / LOOK.Fade, 0, 1)
		if not row or row.n == 0 or c.on <= 0 then
			continue
		end
		local x, z, w, k
		if s == 0 then
			x, z, w, k = line(row, view)
		else
			x, z, w, k = place(row, s)
		end
		if w <= 0 or k <= 0 then
			continue
		end
		local dx, dz = x - view.x, z - view.z
		local dist = sqrt(dx * dx + dz * dz)
		if c.dist == 0 or (tick + c.turn) % (if dist < LOOK.NearBob then LOOK.Bob[1] else LOOK.Bob[2]) == 0 or c.x == 0 then
			c.y = height(x, z)
			-- its foot lies along the slope of the water: no wave may cut it off in a straight line
			local e = max(dist, 1)
			local ox, oz = -dz / e * w * 0.35, dx / e * w * 0.35
			c.slope = clamp((height(x + ox, z + oz) - height(x - ox, z - oz)) / (w * 0.7), -LOOK.TiltMost, LOOK.TiltMost)
		end
		local sheet = if c.pillar then SHEETS.pillar else SHEETS.wall
		-- flames breathe a little; never fast, never by much
		local breath = 1 + 0.12 * noise(now * 0.7 % 256, id * 3.7 + s, 0.5)
		local tall = if c.pillar
			then PATCH.Radius * row.size * (LOOK.LineTall[1] + (LOOK.LineTall[2] - LOOK.LineTall[1]) * rnd(id, 80)) * row.flare * breath
			else sheet.tall * w * row.flare * breath * (0.75 + 0.5 * rnd(id, s + 80))
		c.x, c.z, c.w, c.h, c.dist = x, z, w, tall, dist
		local there
		there, c.pull = depth(view, dx, dz, c.y + tall * 0.43 - view.y, w)
		-- a dying fire gets smaller, not glassy
		w, tall = w * sqrt(k), tall * sqrt(k)
		-- near the camera, on a hull, or before a ship it sinks into its burning patch instead of turning to glass
		there = min(there, off(view, dx, dz, w))
		c.sunk += clamp(there - c.sunk, -dt / LOOK.Sink, dt / LOOK.Sink)
		there = min(c.sunk, there)
		w, tall = w * (LOOK.Sunk + (1 - LOOK.Sunk) * there), tall * (LOOK.Sunk * 0.6 + (1 - LOOK.Sunk * 0.6) * there)
		local clear = c.on * smooth(k * 4) * smooth(there * 1.15)
		-- the whole of the oil may cover only so much of the screen: a flame right before the eye is drawn smaller, then all the lesser ones together
		if clear > 0.02 then
			local one = 0.62 * w * tall / max(screen * dist * dist, 1)
			local cap = most * (if c.pillar then LOOK.OnePillar else LOOK.OneWall)
			local fit = if one > cap then sqrt(cap / one) else 1
			if c.pillar then
				big += min(one, cap)
				fit *= self.fitBig
			else
				small += min(one, cap)
				fit *= self.fit
			end
			c.w, c.h = w * fit, tall * fit
			area += one * fit * fit
			-- the slope as the eye sees it, and the middle of the picture above its foot
			local e = max(dist, 1)
			local level = max(1 - c.pull / e, 0.1)
			c.tilt = math.atan2(c.slope * view.lh, 1) * smooth(level * 2)
			local half = c.h * (0.5 - LOOK.Foot)
			c.cx, c.cy, c.cz = x + dz / e * sin(c.tilt) * half, c.y + cos(c.tilt) * half, z - dx / e * sin(c.tilt) * half
		end
		c.clear = if clear > 0.02 then clear else 0
		c.frame = floor(now * sheet.rate * (0.92 + 0.16 * rnd(id, s + 5)) + rnd(id, s + 6) * sheet.frames) % sheet.frames
		if c.clear > 0 then
			shown += 1
		end
	end
	local tall = if big > 0 then min(most * LOOK.Pillared / big, 1) else 1
	local fit = if small > 0 then clamp((most - big * tall) / small, 0.04, 1) else 1
	self.fitBig += (sqrt(tall) - self.fitBig) * min(dt / LOOK.Ease, 1)
	self.fit += (sqrt(fit) - self.fit) * min(dt / LOOK.Ease, 1)
	self.stats.flames, self.stats.area = shown, area
end

local function flares(self: any, dt: number, view: View, height: any)
	local all, screen, most = 0, 4 * view.tan * view.tan * view.wide, LOOK.Area[self.n] * LOOK.Halos
	for i, f in self.flares do
		f.clear = 0
		if f.key == 0 then
			continue
		end
		local row = self.byId[f.key]
		f.on = clamp(f.on + (if f.want and row then dt else -dt) / LOOK.Fade, 0, 1)
		if not row or row.n == 0 or f.on <= 0 then
			continue
		end
		if (self.tick + i) % LOOK.Bob[2] == 0 or f.x == 0 then
			f.y = height(row.x, row.z)
			row.y = f.y
		end
		f.x, f.z = row.x, row.z
		f.w = max(PATCH.Radius * row.size * LOOK.Glow * (0.9 + 0.1 * row.flare), row.dist * LOOK.GlowMin) * row.strong
		-- from close by the flames are bright enough by themselves
		f.clear = f.on * row.strong * LOOK.GlowClear * (1 - LOOK.GlowOut * (1 - smooth(row.dist / LOOK.FlameOut)))
		local there
		there, f.pull = depth(view, row.x - view.x, row.z - view.z, f.y + f.w * 0.12 - view.y, f.w)
		f.clear *= there
		all += min(f.w * f.w * 0.5 / max(screen * row.dist * row.dist, 1), 1)
		f.w *= self.fitGlow
	end
	self.fitGlow += (sqrt(if all > most then most / all else 1) - self.fitGlow) * min(dt / LOOK.Ease, 1)
	self.stats.area += min(all, most)
end

-- Lays one stroke anew.
local function lay(self: any, m: Mark, now: number, view: View, height: any, near: { any })
	local q, row, px, pz, r, k, i, a, x, z, ax, az, half, wide
	-- a place that can be seen: nothing is spent on strokes behind the eye
	for try = 1, MARK.Tries do
		self.seed += 1
		q = self.seed
		row = near[1 + floor(#near * rnd(q, 1) ^ 1.4)]
		if not row or row.n == 0 then
			return
		end
		local pools = row.pools
		i = floor(rnd(q, 2) * row.n)
		px, pz, r, k = pools[i * 4 + 1], pools[i * 4 + 2], pools[i * 4 + 3], pools[i * 4 + 4]
		a = rnd(q, 3) * TAU
		x, z = px, pz
		local ex, ez = x - view.x, z - view.z
		local e = sqrt(ex * ex + ez * ez)
		if e > MARK.EyeNear and ex * view.lx + ez * view.lz > e * MARK.Seen then
			break
		elseif try == MARK.Tries then
			return
		end
	end
	local pools = row.pools
	if m.kind == 1 then -- burning oil, drawn out along the stream or the ship's course
		local far = r * sqrt(rnd(q, 4)) * 0.95
		x, z = px + cos(a) * far, pz + sin(a) * far
		local w = row.whirl
		if w then
			ax, az = -(z - w.z), x - w.x
		else
			ax, az = row.patch.hx, row.patch.hz
			if ax == 0 and az == 0 then
				ax = 1
			end
		end
		half = MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * rnd(q, 5) ^ 2
	elseif m.kind == 2 then -- the burning edge: laid along the outline, only where no other pool goes on
		x, z = px + cos(a) * r, pz + sin(a) * r
		for j = 0, row.n - 1 do
			if j ~= i and (x - pools[j * 4 + 1]) ^ 2 + (z - pools[j * 4 + 2]) ^ 2 < (pools[j * 4 + 3] * 0.92) ^ 2 then
				return
			end
		end
		local bend = (rnd(q, 6) - 0.5) * 0.7
		ax, az = -sin(a + bend), cos(a + bend)
		half = MARK.RimLong[1] + (MARK.RimLong[2] - MARK.RimLong[1]) * rnd(q, 5)
	end
	if k < 0.99 then
		if rnd(q, 9) > k then
			return -- a dying patch loses its light bit by bit
		end
	end
	local e = sqrt((x - view.x) ^ 2 + (z - view.z) ^ 2)
	half = min(half, e * MARK.Most)
	wide = max(half * (if m.kind == 1 then MARK.OilWide else MARK.RimWide), e * MARK.Wide) -- seen from far a stroke stays wide enough not to glitter
	local l = sqrt(ax * ax + az * az)
	ax, az = ax / l * half, az / l * half
	m.life = MARK.Life[1] + (MARK.Life[2] - MARK.Life[1]) * rnd(q, 10)
	m.born = now
	local ya, yb = height(x - ax, z - az), height(x + ax, z + az)
	local lift = MARK.Lift + e * MARK.Rise
	m.x, m.y, m.z = x, (ya + yb) / 2 + lift, z
	m.ax, m.ay, m.az = ax, (yb - ya) / 2, az
	m.bx, m.bz = -az / half * wide, ax / half * wide
	m.row = row.id
	m.vx, m.vz = 0, 0
	local w = row.whirl
	if w then
		local x2, z2 = OilField.carry(w, x, z, 0.5)
		m.vx, m.vz = (x2 - x) * 2, (z2 - z) * 2
	end
	m.up = (height(x + m.vx * m.life, z + m.vz * m.life, m.life) + lift - m.y) / m.life
end

local function marks(self: any, now: number, view: View, height: any)
	local near = {}
	for i, row in self.rows do
		if i > LOOK.MarkPatches or row.dist > LOOK.MarkReach then
			break
		end
		table.insert(near, row)
	end
	local list, opens = self.marks, LOOK.Opens[self.n]
	local count = #list
	-- only strokes that have closed are laid anew, a few each frame, in turn
	local looked = 0
	while #near > 0 and opens > 0 and looked < count do
		looked += 1
		self.turn = self.turn % count + 1
		local m = list[self.turn]
		if now >= m.born + m.life then
			opens -= 1
			lay(self, m, now, view, height, near)
		end
	end
	for _, m in list do
		local k = (now - m.born) / m.life
		m.open = if k > 0 and k < 1 then 4 * k * (1 - k) else 0
	end
end

local function lamps(self: any, dt: number, now: number, view: View, height: any)
	local sum, dx, dz = 0, 0, 0
	for i, row in self.rows do
		if i > LOOK.MarkPatches then
			break
		end
		if row.n > 0 then
			local e = row.strong * row.size * row.flare * PATCH.Radius ^ 2 / (row.dist ^ 2 * 0.12 + PATCH.Radius ^ 2)
			sum += e
			if row.dist > 1 then
				dx, dz = dx + (row.x - view.fx) / row.dist * e, dz + (row.z - view.fz) / row.dist * e
			end
		end
	end
	for i, l in self.lamps do
		l.power = 0
		if l.key == 0 then
			continue
		end
		local row = if l.key == 1 then nil else self.byId[l.key - 1]
		l.on = clamp(l.on + (if l.want and (l.key == 1 or row) then dt else -dt) / LOOK.Fade, 0, 1)
		local shake = 1 + LOOK.Flicker * noise(now * LOOK.FlickerRate % 256, l.key * 5.3, 0.5) * 2
		if l.key == 1 then
			local d = sqrt(dx * dx + dz * dz)
			if d > 0.0001 then
				local at = LOOK.FillAt
				-- the lamp glides to its new side instead of jumping
				local ex, ez = view.x - view.fx, view.z - view.fz
				local e = max(sqrt(ex * ex + ez * ez), 1)
				local gx, gz, k = view.fx + (dx / d * (1 - LOOK.FillEye) + ex / e * LOOK.FillEye) * at, view.fz + (dz / d * (1 - LOOK.FillEye) + ez / e * LOOK.FillEye) * at, if l.on <= dt / LOOK.Fade then 1 else min(dt * 3, 1)
				l.dx, l.dz = (l.dx or gx - view.fx) + (gx - view.fx - (l.dx or gx - view.fx)) * k, (l.dz or gz - view.fz) + (gz - view.fz - (l.dz or gz - view.fz)) * k
				l.x, l.y, l.z = view.fx + l.dx, view.fy + LOOK.FillUp, view.fz + l.dz
				l.power = l.on * shake * LOOK.FillPower * sum / (0.45 + sum)
			end
		elseif row and row.n > 0 then
			if (self.tick + i) % 2 == 0 or l.x == 0 then
				l.y = height(row.x, row.z) + LOOK.LampUp
			end
			l.x, l.z = row.x, row.z
			l.power = l.on * shake * LOOK.LampPower * row.strong * smooth((LOOK.LampReach - row.dist) / 160)
		end
	end
end

-- The nearest fires as the sea needs them, five numbers each: x, y, z, radius, power.
local function shine(self: any)
	local out, n, most = self.shine, 0, self.fires
	-- the last of them fades as the next one comes as near, so that they can change places unseen
	local nextOne = self.rows[most + 1]
	local cut = if nextOne then min(nextOne.dist, LOOK.MarkReach) else LOOK.MarkReach
	for _, c in self.rows do
		if n == most or c.dist > LOOK.MarkReach then
			break
		end
		local i = n * 5
		out[i + 1], out[i + 2], out[i + 3], out[i + 4], out[i + 5] = c.x, c.y or 0, c.z, PATCH.Radius * c.size, c.strong * c.flare * smooth((cut - c.dist) / LOOK.Shine.Swap)
		n += 1
	end
	for i = n * 5 + 1, #out do
		out[i] = 0
	end
	self.whirl = if self.rows[1] then self.rows[1].whirl else nil
	local burns = self.burns
	table.clear(burns)
	for i = 1, min(#self.rows, most) do
		local c, far = self.rows[i], 0
		if c.dist > LOOK.MarkReach then
			break
		end
		for j = 0, c.n - 1 do
			far = max(far, sqrt((c.pools[j * 4 + 1] - c.x) ^ 2 + (c.pools[j * 4 + 2] - c.z) ^ 2) + c.pools[j * 4 + 3])
		end
		c.reach2 = far * far
		local spots = c.spots
		if not spots then
			spots = {}
			c.spots = spots
		end
		for j = 0, c.n - 1 do
			local o, heat, r = j * 4, c.pools[j * 4 + 4], c.pools[j * 4 + 3]
			spots[o + 1], spots[o + 2], spots[o + 3], spots[o + 4] = c.pools[o + 1] - c.x, c.pools[o + 2] - c.z, heat / (r * r), heat
		end
		for j = #spots, c.n * 4 + 1, -1 do
			spots[j] = nil
		end
		local w, p = c.whirl, c.patch
		local sx, sz = if w then w.z - c.z else p.hx, if w then c.x - w.x else p.hz
		local long = sqrt(sx * sx + sz * sz)
		c.sx, c.sz = if long > 0 then sx / long else 1, if long > 0 then sz / long else 0
		burns[i] = c
	end
end

-- Asked by the sea hundreds of times a frame, so everything that is the same for every corner is worked out once, here.
local S = LOOK.Shine
local ALONG, ACROSS = 1 / LOOK.Shine.TornLong, 1 / LOOK.Shine.TornWide
local REACH, WIDE, DIFFUSE, FACING, FULL = 1 / (S.Reach * S.Reach), S.Wide * S.Wide, S.Power * (1 - S.Slope), S.Power * S.Slope * 3, S.Full
function OilLook.shineAt(list: { number }, x: number, y: number, z: number, nx: number, ny: number, nz: number): number
	local sum = 0
	for i = 1, #list, 5 do
		local power = list[i + 4]
		if power <= 0 then
			break
		end
		local dx, dz = list[i] - x, list[i + 2] - z
		local flat = dx * dx + dz * dz
		if flat * REACH < 1 then
			local r = list[i + 3]
			local dy = list[i + 1] + r * 0.7 - y
			local d2, rr = flat + dy * dy, r * r * WIDE
			local face = dx * nx + dy * ny + dz * nz
			local share = if face > 0 then DIFFUSE + FACING * face / (sqrt(d2) + 1) else DIFFUSE
			sum += power * share * rr / (rr + d2) * max(1 - d2 * REACH, 0)
		end
	end
	return sum / (1 + FULL * sum)
end

-- Rough water breaks a fire's light into glints: thin ones round a whirlpool, along its stream, and across the waves anywhere else.
function OilLook.glintAt(x: number, z: number, whirl: any, now: number): number
	local v
	if whirl then
		local dx, dz = x - whirl.x, z - whirl.z
		local r = max(sqrt(dx * dx + dz * dz), 1)
		v = noise(r / S.GlintWide + now * S.GlintDrift % 256, dx / r * S.GlintRound, dz / r * S.GlintRound)
	else
		v = noise(x / S.GlintLong, z / S.GlintWide, now * S.GlintDrift % 256)
	end
	return S.GlintLow + S.GlintHigh * smooth(v * 2.2 + S.GlintHold)
end

-- 0 to 1: how much of the water there is burning oil itself, torn at its edge. The sea paints it into its own corners, so it lies on every wave.
function OilLook.burnAt(burns: { any }, x: number, z: number, hulls: { number }?): number
	local most = 0
	for _, c in burns do
		local ox, oz = x - c.x, z - c.z
		if ox * ox + oz * oz < c.reach2 then
			-- four numbers a pool, from the patch's middle: place, share of the heat lost per square stud, heat
			local spots, heat = c.spots, most
			for i = 1, #spots, 4 do
				local dx, dz = ox - spots[i], oz - spots[i + 1]
				local h = spots[i + 3] - (dx * dx + dz * dz) * spots[i + 2]
				if h > heat then
					heat = h
				end
			end
			if heat > most then
				-- the streaks belong to the patch and travel with it
				local k = heat * 1.6 - S.Hold + S.Torn * noise((ox * c.sx + oz * c.sz) * ALONG, (ox * c.sz - oz * c.sx) * ACROSS, c.id * 0.37)
				if k > 0 then
					most = max(most, if k < 1 then heat * k * k * (3 - 2 * k) else heat)
				end
			end
		end
	end
	if most > 0.01 and hulls then
		for i = 1, #hulls, 6 do
			local ax, az, fx, fz = x - hulls[i], z - hulls[i + 1], hulls[i + 2], hulls[i + 3]
			most *= smooth(max(abs(ax * fx + az * fz) - hulls[i + 4], abs(ax * fz - az * fx) - hulls[i + 5]) / S.HullFree)
		end
	end
	return most
end

-- Shares of the light on the water, and of the burning oil in it, that show at this place: little beside the eye, all of it far off.
function OilLook.held(x: number, z: number, ex: number, ez: number): (number, number)
	local d = sqrt((x - ex) * (x - ex) + (z - ez) * (z - ez))
	return S.Dark + (1 - S.Dark) * smooth((d - S.DarkFrom) / (S.DarkTo - S.DarkFrom)), S.BurnDark + (1 - S.BurnDark) * smooth((d - S.BurnFrom) / (S.BurnTo - S.BurnFrom))
end

-- patches = by id; view = the eye; height(x, z, ahead?) = the water there now, or so many seconds from now; whirlAt(x, z) = the whirlpool that carries oil born there, or nil.
function OilLook.step(self: any, dt: number, now: number, patches: { [number]: any }, view: View, height: (number, number, number?) -> number, whirlAt: (number, number) -> any)
	self.tick += 1
	local rows = self.rows
	table.clear(rows)
	for _, p in patches do
		local row = read(self, p, now, view, whirlAt)
		if row.n > 0 then
			table.insert(rows, row)
		end
	end
	for id, row in self.byId do
		if row.seen ~= now then
			-- gone from the list (merged): it fades with its last pools, then it is forgotten
			row.gone = (row.gone or 0) + dt
			if row.gone > LOOK.Fade * 2 then
				self.byId[id] = nil
			end
		else
			row.gone = nil
		end
	end
	self.due -= dt
	if self.due <= 0 then
		self.due = LOOK.Rank
		choose(self, view)
	else
		table.sort(rows, function(a, b)
			return a.dist < b.dist
		end)
	end
	flames(self, dt, now, view, height)
	flares(self, dt, view, height)
	marks(self, now, view, height)
	lamps(self, dt, now, view, height)
	shine(self)
end

return OilLook
