--!strict
--!native
-- Purpose: decides what one screen shows of all the burning oil: which flames, how big, how bright, the flares far off, the strokes on the water, the lamps. Numbers only, so tests and films use the very same sums as the game.
-- Dependencies: OilConfig, OilField.
-- Public: new(level) -> look; look:step(dt, now, patches, view, height, whirlAt); then look.cards, look.flares, look.marks, look.lamps, look.embers, look.shine; look.stats; shineAt(shine, x, y, z, nx, ny, nz, eyeX?, eyeY?, eyeZ?) -> 0..1, 0..1, the fires' light on a place of the water, and their mirrored path to the eye; ahead(view, x, z, wide) -> may be seen.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LOOK, PATCH, MARK, SHEETS, FILM = Config.Look, Config.Patch, Config.Look.Mark, Config.Sheets, Config.Sheet
-- math.noise repeats every 256 and rounds large numbers off, so the server clock is always folded to 256 before it goes in.
local sqrt, min, max, clamp, sin, cos, floor, noise, abs = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.floor, math.noise, math.abs
local TAU = 2 * math.pi
local SEATS = 40 -- numbers kept apart for the flames of one patch

-- x, y, z = the eye; fx, fy, fz = what the camera looks at; lx, lz = the level way it looks, one long; tan = tangent of half the field of view, wide = width over height of the screen.
export type View = { x: number, y: number, z: number, fx: number, fy: number, fz: number, lx: number, lz: number, ly: number, lh: number, tan: number, wide: number, hulls: { number }? }
-- One standing flame: its foot in the water at x, y, z; w, h in studs; clear 0..1 how much of it is there; frame counted from 0, mix = how far the next one has come (0 where they do not melt).
export type Card = { key: number, want: boolean, on: number, x: number, y: number, z: number, w: number, h: number, clear: number, frame: number, mix: number, flip: boolean, pillar: boolean, dist: number, pull: number, turn: number, tilt: number, slope: number, sunk: number, cx: number, cy: number, cz: number }
export type Flare = { key: number, on: number, want: boolean, x: number, y: number, z: number, w: number, clear: number, pull: number }
-- A streak on the water: middle, half its length as a vector, half its thickness as a vector; skew = how crooked it is; y0, y1 and r0, r1 = height and rise of its end when last asked of the sea and a gap later.
export type Mark = { key: number, want: boolean, on: number, kind: number, skew: number, lift: number, x: number, z: number, y0: number, y1: number, r0: number, r1: number, last: number, gap: number, y: number, ax: number, ay: number, az: number, bx: number, bz: number, open: number, born: number, life: number, light: number, of: number, size: number, reach: number, px: number, pz: number, lit: number, long: number }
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
		cards[i] = { key = 0, want = false, on = 0, x = 0, y = 0, z = 0, w = 0, h = 0, clear = 0, frame = 0, mix = 0, flip = false, pillar = false, dist = 0, pull = 0, turn = i, tilt = 0, slope = 0, sunk = 0, cx = 0, cy = 0, cz = 0 }
	end
	for i = 1, LOOK.Flares do
		flares[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, w = 0, clear = 0, pull = 0 }
	end
	local oil = {}
	for i = 1, LOOK.Marks[n] do
		-- the kinds are strewn through the list, so that every patch gets some of each
		local k = (i * 0.618034) % 1
		marks[i] = {
			key = 0, want = false, on = 0, kind = if k < MARK.Hot then 1 elseif k < MARK.Hot + MARK.Oil then 2 else 3, skew = 0.15 + 0.4 * rnd(i, 1), lift = MARK.Lift + i % MARK.Layers * MARK.Apart,
			x = 0, z = 0, y0 = 0, y1 = 0, r0 = 0, r1 = 0, last = -1, gap = 1, y = 0, ax = 0, ay = 0, az = 0, bx = 0, bz = 0, open = 0, born = -1e9, life = 0, light = 0, of = 0, size = 1, reach = 1, px = 0, pz = 0, lit = 0, long = 0,
		}
		if marks[i].kind ~= 3 then
			table.insert(oil, marks[i])
		end
	end
	for i = 1, LOOK.Lamps[n] do
		lamps[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, power = 0 }
	end
	return setmetatable({
		n = n, cards = cards, flares = flares, marks = marks, oil = oil, lamps = lamps, embers = {} :: { any }, due = 0, fit = 1, fitBig = 1, fitGlow = 1, tick = 0, turn = 0, seed = 0,
		shine = table.create(LOOK.Shine.Fires[n] * 5, 0) :: { number }, fires = LOOK.Shine.Fires[n], rows = {} :: { any }, burns = {} :: { any }, byId = {} :: { [number]: any }, stats = { flames = 0, area = 0 },
	}, OilLook)
end

-- What is known of one patch for this screen: its pools, its middle, its distance.
local function read(self: any, p: any, now: number, view: View, whirlAt: any): any
	local row = self.byId[p.id]
	if not row then
		row = { pools = {}, n = 0, x = 0, z = 0, near = false, id = p.id, dist = 0, far = 0, now = now }
		self.byId[p.id] = row
	end
	row.patch, row.seen = p, now
	row.whirl = whirlAt(p.x, p.z)
	local pools = row.pools
	if row.dist > LOOK.FarRead and row.n > 0 and (self.tick + p.id) % LOOK.FarTurn ~= 0 and now - row.now < 0.1 then
		-- far off its pools only drift for some frames, in turn with the others
		if row.whirl then
			for i = 1, row.n * 4, 4 do
				pools[i], pools[i + 1] = OilField.drift(row.whirl, pools[i], pools[i + 1], now - row.now)
			end
		end
	else
		row.n = OilField.pools(p, now, row.whirl, pools)
	end
	row.now, row.size, row.strong, row.flare = now, OilField.size(p, now), OilField.strength(p, now) * OilField.lit(p, now), OilField.flare(p, now)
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

-- Where the flame of one seat stands, how wide it is and how hard it burns. It stands on the film of oil: it runs outward with the fire's front, low at first, grows up behind it, and dies where the oil tears or ends.
local function place(row: any, s: number): (number, number, number, number)
	local p, now = row.patch, row.now
	local size, moving = OilField.size(p, now), p.hx ~= 0 or p.hz ~= 0
	local a = (s * 0.618034 + p.id * 0.27) * TAU
	local big = s <= LOOK.Great
	local under = if big then 1 else row.film or 0
	if under <= 0 then
		return 0, 0, 0, 0 -- no low flame on black water: they stand only where the burning film under them is drawn
	end
	-- the big ones close together in the heart, the low ones strewn over the thin film
	local share = if big then 0.13 + 0.07 * rnd(p.id, s + 40) else 0.32 + 0.6 * sqrt(rnd(p.id, s + 40))
	local wu, wv = cos(a) * (if moving then FILM.Long else 1), sin(a)
	local home = PATCH.Radius * FILM.Full * share
	local u, v = wu * home, wv * home
	-- the front has not come this far yet: the flame walks with it
	local far = sqrt(u * u + v * v)
	local run = max((now - p.born - FILM.Ignite) * FILM.Front - FILM.FrontWide, 0)
	local at = min(run / far, size / max(p.goal, 1), 1)
	u, v = u * at, v * at
	local film = OilField.oil(p, u, v, now, size)
	local k = under * OilField.strength(p, now) * smooth((film + 0.02) / 0.1) * smooth((now - p.born - FILM.Ignite) * 2)
	local hx, hz = if moving then p.hx else 1, p.hz
	local x, z = p.x + hx * u - hz * v, p.z + hz * u + hx * v
	if row.whirl then
		x, z = OilField.carry(row.whirl, x, z, now - p.born)
	end
	local grown = FILM.Low + (1 - FILM.Low) * smooth((run - far) / FILM.Front / FILM.Grow + 0.15)
	return x, z, PATCH.Radius * (if big then LOOK.Wall else LOOK.Small) * (0.75 + 0.5 * rnd(row.id, s + 20)) * grown, k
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

OilLook.ahead = ahead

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
	-- long walls first for the fires that can be seen, then for those behind the eye
	local walls = LOOK.Pillars[n]
	for pass = 1, 2 do
		for _, row in rows do
			if walls > 0 and not seats[row.id * SEATS] and (pass == 2 or ahead(view, row.x, row.z, 0)) then
				walls -= 1
				seats[row.id * SEATS] = { row = row, seat = 0 }
			end
		end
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
						local x, z, w, k = place(row, s)
						if w > 0 and k > 0.05 and (pass == 2 or ahead(view, x, z, w)) then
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
	local left, laid = floor(#self.oil / MARK.Each), {}
	for _, row in rows do
		if left == 0 or row.dist > LOOK.MarkReach then
			break
		end
		if ahead(view, row.x, row.z, 0) or row.dist < PATCH.Radius * 2 then
			left -= 1
			for s = 1, MARK.Each do
				laid[row.id * MARK.Slots + s] = row
			end
		end
	end
	seat(self.oil, laid, function(m)
		if m.on == 0 then
			m.last = -1
		end
	end)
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
			-- its foot lies along the slope of the water: no wave may cut it off in a straight line
			local e = max(dist, 1)
			local ox, oz = -dz / e * w * 0.35, dx / e * w * 0.35
			local ya, yb = height(x - ox, z - oz), height(x + ox, z + oz)
			c.y, c.slope = (ya + yb) / 2, clamp((yb - ya) / (w * 0.7), -LOOK.TiltMost, LOOK.TiltMost)
		end
		local sheet = SHEETS.great
		-- flames breathe a little; never fast, never by much
		local breath = 1 + 0.12 * noise(now * 0.7 % 256, id * 3.7 + s, 0.5)
		local tall = if c.pillar
			then PATCH.Radius * row.size * (LOOK.LineTall[1] + (LOOK.LineTall[2] - LOOK.LineTall[1]) * rnd(id, 80)) * row.flare * breath
			elseif s <= LOOK.Great then sheet.tall * w * LOOK.Tall * row.flare * breath * (0.75 + 0.5 * rnd(id, s + 80))
			else w * LOOK.LowTall * breath * (0.7 + 0.6 * rnd(id, s + 80))
		tall = min(tall, w * LOOK.Steep) -- drawn narrower than that it would be a pillar with straight sides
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
		local at = now * sheet.rate * (0.92 + 0.16 * rnd(id, s + 5)) + rnd(id, s + 6) * sheet.frames
		c.frame = floor(at) % sheet.frames
		c.mix = if sheet.soft and self.n > sheet.soft then at % 1 else 0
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

-- Asked by the sea hundreds of times a frame, so everything that is the same for every corner is worked out once, here.
local S = LOOK.Shine
local PATHS = S.PathFires * 5
local REACH, WIDE, DIFFUSE, FACING, FULL = 1 / (S.Reach * S.Reach), S.Wide * S.Wide, S.Power * (1 - S.Slope), S.Power * S.Slope * 3, S.Full
-- The second number, when the eye is given: the broken path of light from the nearest fires to the eye, where the water tilts just so that it mirrors them.
function OilLook.shineAt(list: { number }, x: number, y: number, z: number, nx: number, ny: number, nz: number, ex: number?, ey: number?, ez: number?): (number, number)
	local sum, path = 0, 0
	local vx, vy, vz = 0, 0, 0
	if ex and ey and ez then
		vx, vy, vz = ex - x, ey - y, ez - z
		local e = sqrt(vx * vx + vy * vy + vz * vz) + 1
		vx, vy, vz = vx / e, vy / e, vz / e
	end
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
			if ex and i <= PATHS then
				local d = sqrt(d2) + 1
				local hx, hy, hz = dx / d + vx, dy / d + vy, dz / d + vz
				local m = (nx * hx + ny * hy + nz * hz) / sqrt(hx * hx + hy * hy + hz * hz + 0.0001)
				if m > 0.6 then
					m *= m
					m *= m
					m *= m
					m *= m
					path += power * m * m * S.PathFade / (S.PathFade + d)
				end
			end
		end
	end
	return sum / (1 + FULL * sum), path / (1 + FULL * path)
end

-- 0 to 1: how much of a streak so close to the eye, or to a hull, shows.
local function open(view: View, x: number, z: number, e: number, half: number): number
	local k, hulls = smooth((e - MARK.EyeNear) / MARK.EyeNear), view.hulls
	if hulls and k > 0 then
		for h = 1, #hulls, 6 do
			local hx, hz, fx, fz = x - hulls[h], z - hulls[h + 1], hulls[h + 2], hulls[h + 3]
			k *= smooth((max(abs(hx * fx + hz * fz) - hulls[h + 4], abs(hx * fz - hz * fx) - hulls[h + 5]) - MARK.HullFree) / half)
		end
	end
	return k
end

-- Lays a streak at x, z along the stream, or along ax, az where there is none.
local function lie(m: Mark, view: View, x: number, z: number, w: any, ax: number, az: number, long: number, thick: number)
	if w then
		ax, az = -(z - w.z), x - w.x
	elseif ax == 0 and az == 0 then
		ax = 1
	end
	local dx, dz = x - view.x, z - view.z
	local e = sqrt(dx * dx + dz * dz)
	local half = min(long, e * MARK.Most)
	local l = max(sqrt(ax * ax + az * az), 1e-3)
	-- one that points at the eye looks short: it must be thin too, or it reads as a lozenge
	local across = abs(ax * dz - az * dx) / (l * max(e, 1))
	local wide = max(half * thick, e * MARK.Wide) * (MARK.Slim + (1 - MARK.Slim) * across) / half
	m.x, m.z, m.ax, m.az = x, z, ax / l * half, az / l * half
	m.bx, m.bz = -m.az * wide, m.ax * wide
	m.open = open(view, x, z, e, half)
	m.y = e * MARK.Rise + m.lift
end

-- Burning oil: it belongs to its patch and goes with it. False when there is nothing left to show.
local function oilStreak(m: Mark, row: any, view: View, now: number, dt: number, mine: boolean): boolean
	if not row or row.n == 0 then
		m.on = 0
		return false
	end
	if not mine and m.of == m.key and m.kind == 2 and now - row.patch.fed > PATCH.Spread then
		-- grown patches only drift: worked out anew in its turn, a few multiplications in between
		if row.whirl then
			m.px, m.pz = OilField.drift(row.whirl, m.px, m.pz, dt)
		end
		lie(m, view, m.px, m.pz, row.whirl, row.patch.hx, row.patch.hz, MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * m.long, MARK.OilWide)
		m.open *= smooth(m.on) * m.lit
		return true
	end
	local slot, id, pools, p = m.key % MARK.Slots, row.id, row.pools, row.patch
	local i, a = slot % row.n, rnd(id, slot) * TAU
	local x, z, lit = 0, 0, 0
	if m.kind == 1 then
		-- the pale ones where the flames stand
		local far = pools[i * 4 + 3] * MARK.HotOut * sqrt(rnd(id, slot + 0.3))
		x, z, lit = pools[i * 4 + 1] + cos(a) * far, pools[i * 4 + 2] + sin(a) * far, pools[i * 4 + 4] * 3
	else
		-- the red ones are threads torn off the film's edge
		local moving = p.hx ~= 0 or p.hz ~= 0
		local wu, wv = cos(a) * (if moving then FILM.Long else 1), sin(a)
		local l = sqrt(wu * wu + wv * wv)
		wu, wv = wu / l, wv / l
		-- how far the oil reaches this way is dear to ask and changes only as the patch grows
		local size = OilField.size(p, now)
		if m.of ~= m.key or abs(size - m.size) > MARK.EdgeStep * size then
			m.of, m.size, m.reach = m.key, size, OilField.reach(p, wu, wv, size) / size
		end
		local far = m.reach * size * (MARK.EdgeFrom + (MARK.EdgeTo - MARK.EdgeFrom) * rnd(id, slot + 0.3))
		local u, v, hx, hz = wu * far, wv * far, if moving then p.hx else 1, p.hz
		x, z, lit = p.x + hx * u - hz * v, p.z + hz * u + hx * v, OilField.fire(p, u, v, now) * OilField.strength(p, now) * 2
		if row.whirl then
			x, z = OilField.carry(row.whirl, x, z, now - p.born)
		end
	end
	m.px, m.pz, m.lit, m.long = x, z, smooth(lit), rnd(id, slot + 0.8) ^ 2
	lie(m, view, x, z, row.whirl, p.hx, p.hz, MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * m.long, MARK.OilWide)
	m.open *= smooth(m.on) * m.lit
	return true
end

-- 0 to 1: does a place on the water lie before a fire, as the eye sees it? That is where still water would mirror it: the broken path of light runs from the fire to the eye.
local function mirrored(list: { number }, view: View, x: number, z: number): number
	local most, dx, dz = 0, x - view.x, z - view.z
	local e = max(sqrt(dx * dx + dz * dz), 1)
	for i = 1, #list, 5 do
		if list[i + 4] <= 0 then
			break
		end
		local fx, fz = list[i] - view.x, list[i + 2] - view.z
		local far = max(sqrt(fx * fx + fz * fz), 1)
		if far > e * 0.9 and fx * dx + fz * dz > 0 then
			local aside = abs(fx * dz - fz * dx) / (far * e)
			most = max(most, smooth(1.6 - aside * far / (list[i + 3] * MARK.PathWide)) * min(list[i + 4], 1))
		end
	end
	return MARK.PathElse + (1 - MARK.PathElse) * most
end

-- A glint: firelight broken by the water, anywhere before the eye where enough of it falls. It drifts with the stream, opens and closes.
local function glint(self: any, m: Mark, now: number, dt: number, view: View, height: any): boolean
	if now >= m.born + m.life then
		self.seed += 1
		local q = self.seed % 8192
		local deep = MARK.GlintFrom + (MARK.GlintTo - MARK.GlintFrom) * rnd(q, 1) ^ 2
		local side = (rnd(q, 2) * 2 - 1) * deep * view.tan * view.wide * MARK.GlintSide
		m.x, m.z = view.x + view.lx * deep - view.lz * side, view.z + view.lz * deep + view.lx * side
		local f = floor(rnd(q, 5) ^ 2 * self.fires) * 5
		if rnd(q, 6) < MARK.PathShare and self.shine[f + 5] > 0 and ahead(view, self.shine[f + 1], self.shine[f + 3], 0) then
			-- on the way from a fire to the eye
			local fx, fz = self.shine[f + 1] - view.x, self.shine[f + 3] - view.z
			local far = max(sqrt(fx * fx + fz * fz), 1)
			local at, off = 0.12 + 0.8 * rnd(q, 1), (rnd(q, 2) * 2 - 1) * self.shine[f + 4] * MARK.PathWide * 0.6
			m.x, m.z = view.x + fx * at - fz / far * off * (at + MARK.PathNear), view.z + fz * at + fx / far * off * (at + MARK.PathNear)
		end
		m.light = smooth(((OilLook.shineAt(self.shine, m.x, height(m.x, m.z), m.z, 0, 1, 0)) * mirrored(self.shine, view, m.x, m.z) - MARK.GlintLeast) / MARK.GlintFull)
		m.born, m.last = now, -1
		m.life = if m.light > 0 then MARK.GlintLife[1] + (MARK.GlintLife[2] - MARK.GlintLife[1]) * rnd(q, 3) else 0
		m.key = q
	end
	if m.light <= 0 then
		return false
	end
	local row = self.rows[1]
	local w, x, z = row and row.whirl, m.x, m.z
	if w then
		x, z = OilField.drift(w, x, z, dt)
	end
	lie(m, view, x, z, w, 1, 0, MARK.GlintLong[1] + (MARK.GlintLong[2] - MARK.GlintLong[1]) * rnd(m.key, 4) ^ 2, MARK.GlintWide)
	local k = (now - m.born) / m.life
	m.open *= clamp(4 * k * (1 - k), 0, 1) * m.light
	return true
end

local function marks(self: any, dt: number, now: number, view: View, height: any)
	local list, asks = self.marks, LOOK.Opens[self.n]
	local count = #list
	-- the sea is asked for a few streaks a frame, in turn, how high it will stand when their turn comes again; between the two they ride in a straight line
	local turn = self.turn
	self.turn = (turn + asks) % count
	for i, m in list do
		m.open = 0
		local mine = (i - 1 - turn) % count < asks
		if m.kind == 3 then
			-- a new one opens only in its turn, so that no frame pays for many
			if (now >= m.born + m.life and not mine) or not glint(self, m, now, dt, view, height) then
				continue
			end
		elseif m.key == 0 or not oilStreak(m, self.byId[m.key // MARK.Slots], view, now, dt, (self.tick + i) % LOOK.FarTurn == 0) then
			continue
		end
		local x, z, ax, az = m.x, m.z, m.ax, m.az
		if mine then
			local gap = if m.last < 0 then count / asks * dt else clamp(now - m.last, 0.02, MARK.GapMost)
			local row, nx, nz = self.rows[1], x, z
			if row and row.whirl then
				nx, nz = OilField.carry(row.whirl, x, z, gap)
			end
			if m.last < 0 then
				local ya, yb = height(x - ax, z - az), height(x + ax, z + az)
				m.y1, m.r1 = (ya + yb) / 2, (yb - ya) / 2
				m.y0, m.r0 = m.y1, m.r1
			else
				local past = clamp((now - m.last) / m.gap, 0, MARK.Past)
				m.y0, m.r0 = m.y0 + (m.y1 - m.y0) * past, m.r0 + (m.r1 - m.r0) * past
			end
			local ya, yb = height(nx - ax, nz - az, gap), height(nx + ax, nz + az, gap)
			m.y1, m.r1, m.last, m.gap = (ya + yb) / 2, (yb - ya) / 2, now, gap
		elseif m.last < 0 then
			m.open = 0
			continue
		end
		if m.kind ~= 3 then
			m.on = clamp(m.on + (if m.want then dt else -dt) / LOOK.Fade, 0, 1)
		end
		local at = clamp((now - m.last) / m.gap, 0, MARK.Past)
		m.y += m.y0 + (m.y1 - m.y0) * at
		m.ay = m.r0 + (m.r1 - m.r0) * at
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
			local ex, ez = view.x - row.x, view.z - row.z
			local e = max(sqrt(ex * ex + ez * ez), LOOK.LampEye * 2)
			l.x, l.z = row.x + ex / e * LOOK.LampEye, row.z + ez / e * LOOK.LampEye
			l.power = l.on * shake * LOOK.LampPower * row.strong * smooth((LOOK.LampReach - row.dist) / 160)
		end
	end
end

-- The fires that throw sparks: the nearest that have caught. key, x, y, z, half their width, power 0 to 1.
local function embers(self: any, view: View)
	local out, most = self.embers, LOOK.Embers[self.n]
	table.clear(out)
	for _, row in self.rows do
		if #out == most or row.dist > LOOK.EmberReach then
			break
		end
		if row.n > 0 and row.strong > 0.05 and ahead(view, row.x, row.z, 0) then
			table.insert(out, { key = row.id, x = row.x, y = row.y or 0, z = row.z, half = PATCH.Radius * row.size, power = row.strong * smooth((LOOK.EmberReach - row.dist) / 150) })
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
		if c.strong <= 0 then
			continue -- oil that has not caught gives no light, and must not end the list for the others
		end
		local i = n * 5
		out[i + 1], out[i + 2], out[i + 3], out[i + 4], out[i + 5] = c.x, c.y or 0, c.z, PATCH.Radius * c.size, c.strong * c.flare * smooth((cut - c.dist) / LOOK.Shine.Swap)
		n += 1
	end
	for i = n * 5 + 1, #out do
		out[i] = 0
	end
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
		burns[i] = c
	end
end

-- 0 to 1: how much the water there glows from the oil that burns on it. The sea's corners lie too far apart to draw the oil itself: the streaks do that.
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
				most = heat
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
	marks(self, dt, now, view, height)
	lamps(self, dt, now, view, height)
	embers(self, view)
	shine(self)
end

return OilLook
