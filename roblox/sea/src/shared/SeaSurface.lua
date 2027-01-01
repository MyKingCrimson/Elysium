--!strict
--!native
--!optimize 2
-- Purpose: the drawn water as plain numbers: a grid that follows the camera, fine near it and coarse far out.
-- Dependencies: Sea (the water it is given), SeaField, SeaLight, SeaClear, SeaConfig (no instances: SeaClient puts the numbers into meshes, the offline film draws them).
-- Public: new(layout, palette, water?) -> surface; surface.water = the body of water it draws (Sea.at); surface:follow(x, z), :update(t, ring, ring), :move(t, corner, corner), :slope and :shade(corner, corner). Set .air and .eye for the light.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Sea = require(here:WaitForChild("Sea"))
local Field = require(here:WaitForChild("SeaField"))
local Light = require(here:WaitForChild("SeaLight"))
local Clear = require(here:WaitForChild("SeaClear"))
local Whirl = require(here:WaitForChild("SeaWhirl"))

local REEFS = Field.Index.reefs
local SeaSurface = {}
SeaSurface.__index = SeaSurface

local floor, sqrt, min, max, clamp = math.floor, math.sqrt, math.min, math.max, math.clamp

-- n cells across (a multiple of 4), the finest cell in studs, how many rings (each doubles the cell)
export type Layout = { n: number, cell: number, levels: number }
export type Tone = { deep: { number }, mid: { number }, shallow: { number }, glow: { number } } -- r, g, b in 0..1
export type Palette = { [string]: Tone, foam: any, sand: any, light: any }

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local SECTORS = Config.Look.Sectors
local NEAR_LAND = 700 -- studs to the shore within which the true ground is asked
function SeaSurface.new(layout: Layout, palette: Palette, water: any?)
	local parts: { { ring: number, sector: number, a: number, b: number } } = {}
	local partOf: { number }, grid: { { number } } = {}, {} -- which part a corner is in; per ring the number of the corner at each crossing of its lines, row by row
	local n, cell, levels = layout.n, layout.cell, layout.levels
	local gx: { number }, gz: { number }, level: { number }, first: { number } = {}, {}, {}, {}
	local index: { [number]: number } = {}
	local function key(x: number, z: number): number
		return (x + 100000) * 200000 + z + 100000
	end
	-- corners, ring by ring; a ring's inner edge belongs to the finer grid
	for l = 1, levels do
		local c = cell * 2 ^ (l - 1)
		local half = n / 2
		first[l] = #gx + 1
		local ring: { { number } } = {}
		for iz = -half, half do
			for ix = -half, half do
				if l == 1 or math.abs(ix) > half / 2 or math.abs(iz) > half / 2 then
					local x, z = ix * c, iz * c
					-- what stands right under the eye lies in every direction: a part of its own, -1
					local sector = if l == 1 and max(math.abs(x), math.abs(z)) <= half * c / 2 then -1 else floor((math.atan2(x, -z) / (2 * math.pi) * SECTORS + 0.5) % SECTORS)
					table.insert(ring, { x, z, sector, #ring })
				end
			end
		end
		-- corners that lie the same way stand together, so that what is behind the eye can rest
		table.sort(ring, function(p, q)
			return if p[3] == q[3] then p[4] < q[4] else p[3] < q[3]
		end)
		for _, p in ring do
			gx[#gx + 1], gz[#gz + 1], level[#level + 1] = p[1], p[2], l
			index[key(p[1], p[2])] = #gx
			local last = parts[#parts]
			if last and last.ring == l and last.sector == p[3] then
				last.b = #gx
			else
				table.insert(parts, { ring = l, sector = p[3], a = #gx, b = #gx })
			end
			partOf[#gx] = #parts
		end
	end
	first[levels + 1] = #gx + 1
	for l = 1, min(levels, 2) do
		local c, half = cell * 2 ^ (l - 1), n / 2
		grid[l] = {}
		for iz = -half, half do
			for ix = -half, half do
				table.insert(grid[l], index[key(ix * c, iz * c)])
			end
		end
	end
	local count = #gx
	local tris: { number } = {}
	local function at(x: number, z: number): number
		return index[key(x, z)]
	end
	local function tri(a: number, b: number, c: number)
		table.insert(tris, a)
		table.insert(tris, b)
		table.insert(tris, c)
	end
	local cells: { { number } } = {} -- per ring: where the triangles of each square begin in the list, row by row
	for l = 1, levels do
		local c = cell * 2 ^ (l - 1)
		local half = n / 2
		cells[l] = {}
		local inner = if l == 1 then -1 else half / 2
		for iz = -half, half - 1 do
			for ix = -half, half - 1 do
				cells[l][(iz + half) * n + ix + half + 1] = #tris + 1
				if not (ix >= -inner and ix < inner and iz >= -inner and iz < inner) then
					local x, z = ix * c, iz * c
					local a, b, d, e = at(x, z), at(x + c, z), at(x + c, z + c), at(x, z + c)
					-- the side that touches the finer ring has a corner more in its middle
					local inX, inZ = ix >= -inner and ix < inner, iz >= -inner and iz < inner
					if inX and iz == inner then
						local m = at(x + c / 2, z)
						tri(a, e, m)
						tri(m, e, d)
						tri(m, d, b)
					elseif inX and iz == -inner - 1 then
						local m = at(x + c / 2, z + c)
						tri(e, m, a)
						tri(m, b, a)
						tri(m, d, b)
					elseif inZ and ix == inner then
						local m = at(x, z + c / 2)
						tri(a, m, b)
						tri(m, d, b)
						tri(m, e, d)
					elseif inZ and ix == -inner - 1 then
						local m = at(x + c, z + c / 2)
						tri(b, a, m)
						tri(m, a, e)
						tri(m, e, d)
					elseif (ix + iz) % 2 == 0 then
						tri(a, e, d)
						tri(a, d, b)
					else
						tri(a, e, b)
						tri(b, e, d)
					end
				end
			end
		end
	end
	-- neighbours for the slope of each corner
	local east, west, south, north = table.create(count, 0), table.create(count, 0), table.create(count, 0), table.create(count, 0)
	for i = 1, count do
		local c = cell * 2 ^ (level[i] - 1)
		local function find(dx: number, dz: number): number
			return index[key(gx[i] + dx * c, gz[i] + dz * c)] or index[key(gx[i] + dx * c * 2, gz[i] + dz * c * 2)] or i
		end
		east[i], west[i], south[i], north[i] = find(1, 0), find(-1, 0), find(0, 1), find(0, -1)
	end
	-- the last stretch lies down to still water, so the flat sea beyond can take over
	local edge = table.create(count, 1)
	local reach = n / 2 * cell * 2 ^ (levels - 1)
	for i = 1, count do
		edge[i] = 1 - smooth((max(math.abs(gx[i]), math.abs(gz[i])) / reach - 0.8) / 0.2)
	end
	local tones, tall = {}, {}
	for i, region in Config.Regions do
		tones[i], tall[i] = palette[region.id] or palette.orchard, 0
		for _, wave in region.waves or {} do
			tall[i] += wave.A
		end
	end
	local function zeros(): { number }
		return table.create(count, 0)
	end
	return setmetatable({
		water = water or Sea, -- change it with enter()
		parts = parts, partOf = partOf, grid = grid, -- the corners of each ring by direction (0 = -Z, on towards +X; -1 = round the eye); grid only for the two finest rings
		shifts = {} :: { [number]: any }, kept = 0, soon = nil :: any, older = {} :: { [number]: any }, -- see shift(); the places of the next stand, if ahead() was in time; those of the stand before: every second jump the coarsest ring comes back to them
		n = n, cells = cells, count = count, tris = tris, first = first, levels = levels, level = level, cell = cell,
		reach = n / 2 * cell * 2 ^ (levels - 1), -- half the width of the whole grid
		step = cell * 8, -- the grid jumps this far, so near corners always stand on the same spots of the sea
		cx = 0, cz = 0, gx = gx, gz = gz, east = east, west = west, south = south, north = north,
		ships = nil :: { any }?, -- set by the client: { x, z, yaw, speed, length, beam, slam } per ship near by
		churn = nil :: any, -- set by the client: SeaChurn, the white water that fell back beside the hulls
		raise = nil :: ((number, number) -> number)?, -- set by the client: studs the water stands higher at a rest place, near by only (the wave a bow pushes up)
		ground = nil :: ((number, number) -> number?)?, -- set by the client: height of the true ground at x, z
		places = table.create(count) :: { any }, looks = table.create(count) :: { any }, known = {} :: { [number]: any },
		edge = edge, tones = tones, tall = tall, palette = palette,
		x = zeros(), y = zeros(), z = zeros(), nx = zeros(), ny = table.create(count, 1), nz = zeros(),
		r = zeros(), g = zeros(), b = zeros(), wr = zeros(), wg = zeros(), wb = zeros(), thin = zeros(), -- shown colour, the water's own, how thin the crest is
		alpha = table.create(count, 1), shelf = zeros(), shut = zeros(), window = nil :: number?, under = { 0, 0, 0 }, below = {} :: { any }, night = 0, still = 0, -- how closed the water is, how near its floor, how much a whirlpool closes it, the dark behind it; set by the client: half the width of the clear water, what swims below, the dark hours, the height of still water
		clear = zeros(), low = zeros(), time = 0, -- how much the floor shows, how deep in a trough, the moment worked out
		air = nil :: any, eye = nil :: { number }?, -- set by the client: SeaLight.air() and the camera's place
		dark = 0, left = { 1, 1, 1 }, shine = nil :: ((number, number, number, number, number, number) -> (number, number))?, flare = zeros(), gleam = zeros(), stain = zeros(), lanterns = {} :: { any }, glows = {} :: { any }, ash = 0, -- set by the client: how black it is here, what that leaves of each colour, the firelight (SeaRender.shine); flare = its strength on the foam
		foam = zeros(), light = zeros(), up = zeros(), -- up: what raise added at each corner
	}, SeaSurface)
end

-- Which triangle of the two finest rings covers a rest place, given from the grid's middle: its corners and the shares of the first two. nil outside them.
function SeaSurface.find(self: any, x: number, z: number): (number?, number, number, number, number)
	local n, tris, gx, gz = self.n, self.tris, self.gx, self.gz
	local half = n / 2
	local far, c = max(math.abs(x), math.abs(z)), self.cell
	local l = if far < half * c then 1 else 2
	c *= l
	if far >= half * c then
		return nil, 0, 0, 0, 0
	end
	local at = (floor(z / c) + half) * n + floor(x / c) + half + 1
	local k = self.cells[l][at]
	for q = k, k + 6, 3 do
		local a, b, d = tris[q], tris[q + 1], tris[q + 2]
		if not d then
			break
		end
		local ax, az, bx, bz, dx, dz = gx[a], gz[a], gx[b], gz[b], gx[d], gz[d]
		local area = (bz - dz) * (ax - dx) + (dx - bx) * (az - dz)
		local wa = ((bz - dz) * (x - dx) + (dx - bx) * (z - dz)) / area
		local wb = ((dz - az) * (x - dx) + (ax - dx) * (z - dz)) / area
		if wa > -1e-6 and wb > -1e-6 and wa + wb < 1 + 1e-6 then
			return a, b, d, wa, wb
		end
	end
	return nil, 0, 0, 0, 0
end

-- Goes over to another water: nothing it knew holds there. follow() then reads every place anew.
function SeaSurface.enter(self: any, water: any)
	self.water, self.known, self.older, self.soon = water, {}, {}, nil
	table.clear(self.places)
end

-- Looks at the true ground under the next corners near the eye, a few a call, and keeps what it finds.
function SeaSurface.look(self: any, count: number)
	local ground, last = self.ground, self.first[min(self.levels, 2) + 1] - 1
	if not ground then
		return
	end
	for _ = 1, count do
		self.looking = (self.looking or 0) % last + 1
		local i = self.looking
		local place = self.places[i]
		if place and math.abs(place.shore) < NEAR_LAND then
			local x, z = self.cx + self.gx[i], self.cz + self.gz[i]
			place.bed = ground(x, z) or self.water.bed(x, z)
		end
	end
end

local KEPT = 12 -- moves of the grid that are remembered (shift)
local REEF = Config.Reef
local function spotAt(self: any, px: number, pz: number, level: number): any
	local place = self.water.place(px, pz)
	local look = table.create(17, 0) -- four colours, the full height of the waves here, coral below and which of its two lights; at a river's mouth also its share of the colour and of the foam line
	for r, tone in self.tones do
		local w = place.weights[r]
		if w > 0.004 then
			look[13] += self.tall[r] * w
			for c = 1, 3 do
				look[c] += tone.deep[c] * w
				look[c + 3] += tone.mid[c] * w
				look[c + 6] += tone.shallow[c] * w
				look[c + 9] += tone.glow[c] * w
			end
		end
	end
	-- the reefs show through: pale sandbanks and dark coral in patches
	local reef = place.weights[REEFS]
	if reef > 0.05 then
		local n = math.noise(px / REEF.Bank, pz / REEF.Bank, 3.7) + 0.45 * math.noise(px / 74, pz / 74, 9.1)
		local bank = smooth((n - 0.05) / 0.25) * reef * 0.85
		-- coral heads: round dark spots with a clear edge, in groups, beside the sandbanks rather than on them
		local head = math.noise(px / REEF.Head, pz / REEF.Head, 5.9) + 0.3 * math.noise(px / REEF.Patch, pz / REEF.Patch, 1.3)
		local coral = smooth((head - REEF.HeadFrom) / REEF.HeadSoft) * reef * (0.9 - 0.35 * bank)
		look[14], look[15] = coral, smooth(math.noise(px / REEF.Patch, pz / REEF.Patch, 6.4) * 2.5 + 0.5)
		for c = 1, 3 do
			local pale, dark = look[c + 6], self.palette.coral[c]
			look[c] += (pale - look[c]) * bank + (dark - look[c]) * coral
			look[c + 3] += (pale - look[c + 3]) * bank + (dark - look[c + 3]) * coral
		end
	end
	-- a river carries its colour out: dark over the deep, clear and brownish over the sand
	local wine = self.palette.river
	if wine then
		local share, seam = Field.stain(px, pz)
		if share > 0 or seam > 0 then
			for c = 1, 3 do
				local thin = wine.edge[c] + (self.palette.sand[c] - wine.edge[c]) * 0.22
				look[c] += (wine.deep[c] - look[c]) * share
				look[c + 3] += ((wine.deep[c] + wine.edge[c]) / 2 - look[c + 3]) * share
				look[c + 6] += (thin - look[c + 6]) * share
				look[c + 9] += (wine.foam[c] - look[c + 9]) * share
			end
			look[16], look[17] = share, seam
		end
	end
	-- near the camera the true ground (if the caller can read it) decides where the edge of the water lies
	local ground: any = self.ground
	if ground ~= nil and level <= 2 and math.abs(place.shore) < NEAR_LAND then
		place.bed = ground(px, pz) or place.bed
	end
	return { place, look, level <= 2 }
end

-- Reads every place under the grid as it stands over cx, cz; what was known stays known. rest is called often and may yield.
local function stand(self: any, cx: number, cz: number, rest: (() -> ())?): any
	local known, older, kept = self.known, self.older, {}
	local places, looks = table.create(self.count), table.create(self.count)
	local gx, gz, level, cell, ground = self.gx, self.gz, self.level, self.cell, self.ground
	for i = 1, self.count do
		local px, pz = cx + gx[i], cz + gz[i]
		local id = floor(px / cell + 1e6 + 0.5) * 4e6 + floor(pz / cell + 1e6 + 0.5)
		local spot = known[id] or older[id]
		local fresh = not spot or (ground and not spot[3] and level[i] <= 2)
		if fresh then
			spot = spotAt(self, px, pz, level[i])
		end
		kept[id], places[i], looks[i] = spot, spot[1], spot[2]
		if rest and (fresh or i % 64 == 0) then
			rest()
		end
	end
	return { water = self.water, cx = cx, cz = cz, known = kept, places = places, looks = looks }
end

-- Works out the places the grid will need when it stands over x, z, without moving it. rest may yield.
function SeaSurface.ahead(self: any, x: number, z: number, rest: () -> ())
	local cx, cz = floor(x / self.step + 0.5) * self.step, floor(z / self.step + 0.5) * self.step
	self.soon = nil
	self:shift(cx - self.cx, cz - self.cz, rest)
	self.soon = stand(self, cx, cz, rest)
end

-- When the grid moves by dx, dz: same[i] = the old corner that stood where corner i comes to stand (0 = none); mixed = for the others { i, then for each ring that covers the spot
-- its four old corners and the spot's place between them, 0 to 1 }. The same for every jump by as much, so it is kept.
function SeaSurface.shift(self: any, dx: number, dz: number, rest: (() -> ())?): { same: { number }, mixed: { { number } } }
	local cell, gx, gz, level, count = self.cell, self.gx, self.gz, self.level, self.count
	local function key(x: number, z: number): number
		return floor(x / cell + 0.5) * 65536 + floor(z / cell + 0.5)
	end
	local name = key(dx, dz)
	local found = self.shifts[name]
	if found then
		return found
	end
	local old = {}
	for i = 1, count do
		old[key(gx[i], gz[i])] = i
	end
	local same, mixed = table.create(count, 0), {}
	for i = 1, count do
		local x, z = gx[i] + dx, gz[i] + dz
		local j = old[key(x, z)]
		if j and level[j] <= level[i] then
			same[i] = j
		else
			local list = { i }
			for l = level[i], self.levels do
				local c = cell * 2 ^ (l - 1)
				local u, v = x / c + 1e-6, z / c + 1e-6
				local x0, z0 = floor(u) * c, floor(v) * c
				local a, b, d, e = old[key(x0, z0)], old[key(x0 + c, z0)], old[key(x0, z0 + c)], old[key(x0 + c, z0 + c)]
				if a and b and d and e then
					table.move({ a, b, d, e, u % 1, v % 1 }, 1, 6, #list + 1, list)
				end
			end
			table.insert(mixed, list)
		end
		if rest and i % 64 == 0 then
			rest()
		end
	end
	self.kept += 1
	if self.kept > KEPT then
		self.kept, self.shifts = 1, {}
	end
	found = { same = same, mixed = mixed }
	self.shifts[name] = found
	return found
end

-- Moves the grid under the camera. Returns true when it jumped (the caller then moves its parts as well).
-- rest, if given, is called between corners and may yield, so that a long jump can be spread over frames (sea_jump)
function SeaSurface.follow(self: any, x: number, z: number, rest: (() -> ())?): boolean
	local cx, cz = floor(x / self.step + 0.5) * self.step, floor(z / self.step + 0.5) * self.step
	if cx == self.cx and cz == self.cz and self.places[1] then
		return false
	end
	local now = self.soon
	self.soon = nil
	if not now or now.water ~= self.water or now.cx ~= cx or now.cz ~= cz then
		now = stand(self, cx, cz, rest)
	end
	self.cx, self.cz, self.places, self.looks = cx, cz, now.places, now.looks
	self.known, self.older = now.known, self.known
	-- the dark behind the clear water takes the deep colour at the middle of the grid
	local tone, middle = Config.Clear.Tone, self.water.place(cx, cz)
	local dark = { 0, 0, 0 }
	for r, own in self.tones do
		for c = 1, 3 do
			dark[c] += own.deep[c] * middle.weights[r] * tone
		end
	end
	self.under = dark
	return true
end

-- White water a ship leaves: a collar round the hull and two arms that open behind her. ships = the sailing client's list.
local WAKE = Config.Wake
-- Only the ships whose white water can touch the grid; nil when there are none.
local function wakesNear(ships: { any }?, cx: number, cz: number, half: number): { any }?
	local near = nil
	for _, ship in ships or {} do
		local reach = ship.length + ship.speed * WAKE.Seconds + half * 1.42
		if (ship.x - cx) ^ 2 + (ship.z - cz) ^ 2 < reach * reach then
			near = near or {}
			table.insert(near :: { any }, ship)
		end
	end
	return near
end
local function wakeAt(ships: { any }, x: number, z: number): number
	local foam = 0
	for _, ship in ships do
		local dx, dz = x - ship.x, z - ship.z
		local reach = ship.length + ship.speed * WAKE.Seconds
		if dx * dx + dz * dz < reach * reach then
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local ahead, side = dx * ax + dz * az, math.abs(dx * az - dz * ax)
			local go = min(ship.speed / WAKE.Full, 1)
			local touch = if ship.fore then 1 - smooth((ahead - ship.fore - 2) / 6) else 1 -- no white water ahead of where the hull meets the sea
			local e = sqrt((ahead / (ship.length * 0.54)) ^ 2 + (side / (ship.beam * 0.75)) ^ 2)
			foam = max(foam, touch * (1 - smooth(math.abs(e - 1) / 0.45)) * (0.55 + 0.4 * max(go, ship.slam or 0)))
			local behind = -ahead + ship.length * 0.35
			if behind > 0 then
				local arm = ship.beam * 0.45 + behind * WAKE.Open
				local gone = behind / (ship.speed * WAKE.Seconds + 1)
				local age = 1 - smooth(gone)
				local ridge = 1 - smooth(math.abs(side - arm) / (ship.beam * 0.35 + behind * 0.05))
				local churn = (1 - smooth(side / arm)) * 0.6
				-- it opens in holes, wider with age, so the water shows through; the churned middle goes first
				local whole = smooth(math.noise(x / WAKE.Hole, z / WAKE.Hole, 5.3) * 1.5 + 1.2 - WAKE.Bite * gone)
				foam = max(foam, touch * go * age * whole * max(ridge, churn * (0.4 + 0.6 * age)))
			end
		end
	end
	return min(foam, 0.95)
end

local GREAT = Config.Great.Height
local MIST_HIGH = Config.Light.Mist.High
local PALE, PALE_W = Config.Look.Pale[1], Config.Look.Pale[2] - Config.Look.Pale[1]
local CLEAR, CLEAR_W = Config.Look.Clear[1], Config.Look.Clear[2] - Config.Look.Clear[1]
local STEPS = Config.Light.Steps
local HEIGHT, HEIGHT_FULL, STREAK = Config.Light.Height, Config.Light.HeightFull, Config.Light.Streak
local LAND, CAPS = Config.Shore.LandSink, Config.Shore.CapFold
local BEAST = Config.Beasts.Look
local TURNING = Config.Strokes.tone
local SHELF = Config.Light.Shelf
-- The grain of the brush at one spot: the stray border of the three steps, the torn edge, and (when first needed) the lines of old foam.
local function grainOf(place: any, x: number, z: number): { number }
	local grain = { math.noise(x / 40, z / 17, 3.7) + 0.2 * math.noise(x / 15, z / 9, 8.2), 0.72 + 0.6 * math.noise(x / 17, z / 17, 6.6) }
	place.grain = grain
	return grain
end
local function linesOf(grain: { number }, x: number, z: number): number
	local across, along = (x * 0.55 - z * 0.83) / STREAK.Across, x * 0.83 + z * 0.55
	local line = max(math.noise(across, along / STREAK.Along[1], 4.4) - 0.08, math.noise(across * 0.7, along / STREAK.Along[2], 9.4))
	local gap = smooth((math.noise(x / STREAK.Gap, z / STREAK.Gap, 2.2) + 0.22) / 0.3)
	local k = gap * smooth((line - 0.12) / 0.3)
	grain[3] = k
	return k
end
-- Works out the rings from..to (1 = finest) for server time t: positions, slopes, colours and white water.
function SeaSurface.update(self: any, t: number, from: number, to: number)
	self:move(t, self.first[from], self.first[to + 1] - 1)
	self:slope(self.first[from], self.first[to + 1] - 1)
end

-- Corners a..z1 only, so that a caller can spread one ring over several frames.
function SeaSurface.move(self: any, t: number, a: number, z1: number)
	local X, Y, Z = self.x, self.y, self.z
	local cx, cz, gx, gz = self.cx, self.cz, self.gx, self.gz
	local R, G, B, F, M, thin = self.wr, self.wg, self.wb, self.foam, self.light, self.thin
	local clear, low, shelf, shut, stain = self.clear, self.low, self.shelf, self.shut, self.stain
	self.time = t
	local water = self.water
	local WHIRL, SUNK, shape, whirl, calming = water.whirlpool, water.sunk, water.surface, water.whirl, water.mercy
	local places, looks = self.places, self.looks
	local foamTone, sandTone, lightTone = self.palette.foam, self.palette.sand, self.palette.light
	local foamR, foamG, foamB, sandR, sandG, sandB, lightR, lightG, lightB = foamTone[1], foamTone[2], foamTone[3], sandTone[1], sandTone[2], sandTone[3], lightTone[1], lightTone[2], lightTone[3]
	local level, cell, UP, night = self.level, self.cell, self.up, self.night
	local edge, ships, churn, raise = self.edge, wakesNear(self.ships, cx, cz, self.reach), self.churn, self.raise
	for i = a, z1 do
		local place = places[i]
		local x, z = cx + gx[i], cz + gz[i]
		if place.shore < -LAND then
			X[i], Y[i], Z[i], F[i], M[i], thin[i], UP[i] = x, SUNK, z, 0, 0, 0, 0 -- under the land nobody sees it
		else
			local minL = cell * 2 ^ (level[i] - 1) * 2.5
			local y, ox, oz, foam, depth, fold, lift, still, oily, hers = shape(place, x, z, t, minL)
			if ships and level[i] <= 3 then
				foam = max(foam, wakeAt(ships, x + ox, z + oz)) -- where the corner is drawn, not where it rests
				if churn then
					foam = max(foam, churn:at(x + ox, z + oz))
				end
			end
			local rim = edge[i]
			if rim < 1 then
				ox *= rim
				oz *= rim
				y = place.bed + still + (y - place.bed - still) * rim
				foam *= rim
			end
			local up = if raise and level[i] <= 2 then raise(x, z) * rim else 0
			y += up
			UP[i] = up
			X[i], Y[i], Z[i] = x + ox, y, z + oz
			local look, grain = looks[i], place.grain or grainOf(place, x, z)
			-- shallow water is pale, the shelf is clear, the deep is dark
			local thick = still + max(lift, 0) * 5 -- a tall wave is dark, however thin the water it stands in
			local s1 = 1 - smooth((thick - PALE) / PALE_W)
			local s2 = 1 - smooth((thick - CLEAR) / CLEAR_W)
			local wet = 1 - smooth(depth / 3.2)
			local gloom = 1 - 0.55 * smooth(lift / (GREAT * 0.55)) -- the great wave comes in dark
			local rise = y - place.bed - still - hers * BEAST.Own - up * 0.6 -- above or below the still water; what a leviathan lifts is her shape and not a crest
			local r, arm = whirl(x, z, t)
			local turning = 0 -- how much of the whirlpool there is here
			if r then
				turning = 1 - smooth((r - 900) / 1300)
				rise = (rise - Whirl.dish(WHIRL, r)) / (1 + 5 * turning) -- its slope is no wave, and its waves stand far higher than this sea's own
			end
			shut[i] = turning
			local tone = gloom * (1 + SHELF * s2) * (1 + HEIGHT * clamp(rise / HEIGHT_FULL, -1, 1)) * (1 + (Light.cloud(x, z, t) - 1) * rim * (1 - turning))
			tone *= 1 - BEAST.Dark * oily
			if r then
				local road = smooth((arm - 0.4) / 0.2) -- the border between the dark road and the white arm; SeaStrokes tears it
				tone *= (1 + (TURNING[1] + (TURNING[2] - TURNING[1]) * road - 1) * turning) * Whirl.light(WHIRL, r)
				-- a ridge has a dark face and light in its upper edge
				local ridge, face = Whirl.ridge(WHIRL, x, z, t, minL)
				tone *= 1 + (0.55 * smooth((ridge - 0.35) / 0.5) - 0.34 * smooth(0.45 - ridge * 0.6 + 0.4 * face)) * turning * (0.4 + 0.6 * road)
			end
			-- the three steps: which one this corner stands in, its border straying like a brush
			local full = max(look[13], 1)
			local at = rise / full + STEPS.Wander * grain[1]
			local middle, crest = smooth((at - STEPS.Middle) / STEPS.Soft), smooth((at - STEPS.Crest) / STEPS.Soft)
			local out = sqrt(gx[i] * gx[i] + gz[i] * gz[i])
			local near = 1 - smooth((out - STEPS.InkNear) / (STEPS.InkFar - STEPS.InkNear))
			if near > 0 and full > 15 then
				tone *= 1 - STEPS.Ink * near * max(1 - math.abs(at - STEPS.Crest + 0.02) / 0.09, 0) * (1 - s2)
			end
			-- thin lines of old foam drawn out down the wind, only where the sea runs high
			if level[i] <= 3 then
				local high = smooth((math.abs(rise) + 8 * math.abs(fold) - STREAK.From) / (STREAK.Full - STREAK.From))
				high *= 1 - oily
				if high > 0 then
					foam = max(foam, STREAK.Most * high * (grain[3] or linesOf(grain, x, z)))
				end
			end
			-- light shines through the top of a wave
			local glow = min(smooth((fold - 0.12) / 0.6) * 0.55 + smooth((lift - GREAT * 0.7) / (GREAT * 0.35)) * 0.5, 0.6)
			glow = max(glow, crest * STEPS.Glow * clamp(full / 20, 0.4, 1) * (1 - smooth(lift / (GREAT * 0.3))))
			-- white water where the swell folds over, and a lace along the very edge
			foam = max(foam, smooth((fold - CAPS) / 0.3) * 0.9)
			if depth < 3 and depth > -1.5 then
				-- the edge itself, torn into tongues, and behind it the thinner line the last wave left
				local torn = grain[2]
				foam = max(foam, 0.95 * torn * (1 - math.abs(depth - 0.6) / 2.4))
			elseif depth >= 3 and depth < 11 and level[i] <= 3 then -- farther out the grid is too coarse for it: it would lie there as white specks
				local rest = math.noise(x / 26, z / 26, t / 9)
				foam = max(foam, 0.42 * smooth((rest - 0.05) / 0.3) * (1 - math.abs(depth - 6.5) / 4.5))
			end
			-- where a river comes out of the sea a low line of foam turns in small eddies
			local seam = look[17]
			stain[i] = look[16]
			if seam > 0 then
				local u, v = x / 15 + 1.6 * math.noise(x / 40, z / 40, t / 11), z / 15 + 1.6 * math.noise(z / 40, x / 40, t / 13 + 4)
				foam = max(foam, 0.85 * smooth(seam * 1.6) * smooth((0.27 - math.abs(math.noise(u, v, t / 17))) / 0.2) * smooth(0.55 + 1.6 * math.noise(x / 52, z / 52, t / 20 + 9)))
			end
			-- by night the white road behind a wave is only a few long lines along the coast, seen from afar
			if r then
				foam *= smooth((r / WHIRL.brim - 0.6) / 0.5) -- swallowed: nothing is white in the throat
			end
			if night > 0 and foam > 0 then
				local far = night * smooth((out - 110) / 130)
				local line = smooth((math.noise(place.shore / 85, (x * place.outZ - z * place.outX) / 900, t / 60) - 0.16) / 0.16)
				foam *= 1 - far * (1 - 0.6 * line)
			end
			-- her mercy: where the sea lays itself down, a pale light runs along its edge
			local mercy = calming(place, x, z, t) * (1 - smooth(math.abs(depth - 0.8) / 2.6))
			local mid, sandy, white, pale = max(s2, middle * gloom * 0.8), wet * 0.75, foam * 0.18, mercy * 0.9
			local r1, g1, b1 = look[1] + (look[4] - look[1]) * mid, look[2] + (look[5] - look[2]) * mid, look[3] + (look[6] - look[3]) * mid
			r1, g1, b1 = (r1 + (look[7] - r1) * s1) * tone, (g1 + (look[8] - g1) * s1) * tone, (b1 + (look[9] - b1) * s1) * tone
			r1, g1, b1 = r1 + (sandR - r1) * sandy, g1 + (sandG - g1) * sandy, b1 + (sandB - b1) * sandy
			r1, g1, b1 = r1 + (foamR - r1) * white, g1 + (foamG - g1) * white, b1 + (foamB - b1) * white
			R[i], G[i], B[i] = r1 + (lightR - r1) * pale, g1 + (lightG - g1) * pale, b1 + (lightB - b1) * pale
			F[i], M[i], thin[i] = min(max(foam, mercy * 0.8), 1), mercy, glow
			shelf[i] = s2
			clear[i], low[i] = max(s2, place.weights[REEFS], turning * 0.7), clamp(0.5 - rise / MIST_HIGH, 0, 1) * (1 - turning)
		end
	end
end

function SeaSurface.slope(self: any, a: number, z1: number)
	local X, Y, Z = self.x, self.y, self.z
	local NX, NY, NZ, east, west, south, north = self.nx, self.ny, self.nz, self.east, self.west, self.south, self.north
	for i = a, z1 do
		local e, w, s, n = east[i], west[i], south[i], north[i]
		local ax, ay, az = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w]
		local bx, by, bz = X[s] - X[n], Y[s] - Y[n], Z[s] - Z[n]
		local ux, uy, uz = by * az - bz * ay, bz * ax - bx * az, bx * ay - by * ax
		local m = sqrt(ux * ux + uy * uy + uz * uz)
		if m > 1e-6 then
			NX[i], NY[i], NZ[i] = ux / m, uy / m, uz / m
		end
	end
	self:shade(a, z1)
end

local CLEARING, FIRE, LAMP = Config.Clear, Config.Fire, Config.Lantern

-- Beside a hull the water is closed: 1 at her planks, 0 where it is as clear as anywhere.
local function besideHull(ships: { any }, x: number, z: number): number
	local from, to = CLEARING.Hull[1], CLEARING.Hull[2]
	local most = 0
	for _, ship in ships do
		local dx, dz = x - ship.x, z - ship.z
		local reach = (ship.length + ship.beam) * 0.5 + to
		if dx * dx + dz * dz < reach * reach then
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local ahead = max(math.abs(dx * ax + dz * az) - ship.length * 0.5, 0)
			local side = max(math.abs(dx * az - dz * ax) - ship.beam * 0.5, 0)
			most = max(most, 1 - smooth((sqrt(ahead * ahead + side * side) - from) / (to - from)))
		end
	end
	return most
end

-- Bright water has to stay closed enough to be that bright over the dark behind it.
local function closedFor(r: number, g: number, b: number, under: { number }): number
	return max((r - under[1]) / (1 - under[1]), (g - under[2]) / (1 - under[2]), (b - under[3]) / (1 - under[3]))
end

-- What swims below, made ready for the corners.
local function spotsFor(below: { any }, level: number): { any }
	local out = {}
	for i = 1, min(#below, CLEARING.Spots) do
		local s = below[i]
		local deep = max(level - s.y, 0)
		local to = s.to
		-- a long body: a line from here to there, its radius running from the one to the other
		local dx, dz = if to then to.x - s.x else 0, if to then to.z - s.z else 0
		local r1 = if to then to.radius else s.radius
		local soft = if s.light then 0 else CLEARING.Feather[1] + CLEARING.Feather[2] * deep
		out[i] = {
			x = s.x, y = s.y, z = s.z, dx = dx, dz = dz, long = max(dx * dx + dz * dz, 1e-6), r = s.radius, dr = r1 - s.radius, soft = soft,
			bend = deep * CLEARING.Bend, mx = s.x + dx / 2, mz = s.z + dz / 2, reach = (sqrt(dx * dx + dz * dz) / 2 + max(s.radius, r1) + soft) ^ 2,
			colour = s.colour, strength = s.strength, light = s.light,
		}
	end
	return out
end

-- The light of this hour on corners a..z1, as the eye sees it. Without air and eye the water keeps its own colour.
function SeaSurface.shade(self: any, a: number, z1: number)
	local X, Y, Z, NX, NY, NZ = self.x, self.y, self.z, self.nx, self.ny, self.nz
	local R, G, B, WR, WG, WB, thin, F, M = self.r, self.g, self.b, self.wr, self.wg, self.wb, self.thin, self.foam, self.light
	local air, eye, looks = self.air, self.eye, self.looks
	if not air or not eye then
		table.move(WR, a, z1, a, R)
		table.move(WG, a, z1, a, G)
		table.move(WB, a, z1, a, B)
		return
	end
	local ex, ey, ez = eye[1], eye[2], eye[3]
	local clear, low, level, cell, t = self.clear, self.low, self.level, self.cell, self.time
	local alpha, shelf, shut, window, under, night = self.alpha, self.shelf, self.shut, self.window, self.under, self.night
	local gx, gz, living = self.gx, self.gz, self.palette.living
	local spots = spotsFor(self.below, self.still)
	local ships, shine, flare = self.ships, self.shine, self.flare
	local SUNK = self.water.sunk
	local kr, kg, kb = self.left[1], self.left[2], self.left[3]
	local glows, ROUGH, GIVE, FADE, SIDES = self.glows, Config.Sheen.Rough, Config.Sheen.Give, Config.Sheen.Fade, Config.Sheen.Sides
	local ash, black, lanterns, gleam = self.ash, self.dark, self.lanterns, self.gleam
	for i = a, z1 do
		if Y[i] == SUNK then
			continue
		end
		local vx, vy, vz = ex - X[i], ey - Y[i], ez - Z[i]
		local m = sqrt(vx * vx + vy * vy + vz * vz) + 1e-6
		local look = looks[i]
		if vy < 0 and NX[i] * vx + NY[i] * vy + NZ[i] * vz < 0 then
			-- seen from below: day falls through, and nothing is mirrored
			local k = 0.35 + 0.4 * thin[i]
			alpha[i] = if window and max(math.abs(gx[i]), math.abs(gz[i])) < window * 0.95 then CLEARING.FromBelow else 1
			R[i], G[i], B[i] = (WR[i] + (look[10] - WR[i]) * k) * kr, (WG[i] + (look[11] - WG[i]) * k) * kg, (WB[i] + (look[12] - WB[i]) * k) * kb
			flare[i], gleam[i] = 0, 0
			continue
		end
		vx, vy, vz = vx / m, vy / m, vz / m
		local path = Light.path(air, vx, vy, vz, m, X[i], Z[i], t, cell * 2 ^ (level[i] - 1))
		local r, g, b = Light.shade(air, vx, vy, vz, NX[i], NY[i], NZ[i], thin[i], look[10], look[11], look[12], WR[i], WG[i], WB[i], max(F[i], M[i]), m, clear[i], low[i], path)
		-- by day a near floor throws light back into the water; by night none comes back, and what shines there needs the dark
		if night > 0 and shelf[i] > 0 then
			local left = 1 - CLEARING.Unlit * night * shelf[i] * (1 - F[i])
			r, g, b = r * left, g * left, b * left
		end
		-- nor may the pale seas shine: their own colour goes down into the same dark blue
		if night > 0 then
			local k = night * smooth((WR[i] - 0.2) / 0.3) * (1 - F[i])
			r, g, b = r * (1 - 0.74 * k), g * (1 - 0.5 * k), b * (1 - 0.38 * k)
		end
		-- the reefs glow by themselves in the dark, in slow breaths
		if look[14] > 0.02 and night > 0 then
			local BREATH = CLEARING.Breath
			local group = CLEARING.Cluster
			local shining = group[2] + (1 - group[2]) * smooth(math.noise(X[i] / group[1], Z[i] / group[1], 8.3) * 2.4)
			local k = look[14] * shining * night * CLEARING.Glow * (0.75 + math.noise(X[i] / BREATH[1], Z[i] / BREATH[1], t / BREATH[2]) * 0.5) * (1 - F[i])
			local one, two, hue = living[1], living[2], look[15] * CLEARING.Violet
			r += (one[1] + (two[1] - one[1]) * hue - r) * k
			g += (one[2] + (two[2] - one[2]) * hue - g) * k
			b += (one[3] + (two[3] - one[3]) * hue - b) * k
		end
		local a, by = 1, 0 -- how closed the water is here, how near a hull
		local out = max(math.abs(gx[i]), math.abs(gz[i]))
		if window and out < window then
			local D = CLEARING.Drift
			local patch = D[3] + (1 - D[3]) * smooth(math.noise(X[i] / D[1], (Z[i] + t * D[2]) / D[1], t / 14) * 1.6 + 0.55)
			a = Clear.opacity(NX[i] * vx + NY[i] * vy + NZ[i] * vz, out / window, max(F[i], M[i]), air.grey, 1 - clear[i])
			a = 1 - (1 - a) * patch
			if ships then
				by = besideHull(ships, X[i], Z[i])
				a += (1 - a) * by
			end
			a = max(a, closedFor(r, g, b, under))
		end
		-- bodies and lights below, painted where the eye cannot look in; their shine spreads in the clear water too, most at night, because their own bodies are lost there soon
		local closed = max(smooth((a - 0.6) / 0.4), CLEARING.Halo * (0.5 + 0.5 * night)) * (1 - F[i])
		local dark, body = 0, nil -- the bodies form one shape: where two meet it gets no darker
		local lr, lg, lb = 0, 0, 0 -- the lights come after them, or a creature's own shadow would swallow its lamps
		for _, s in spots do
			-- where the line of sight through this corner reaches the depth of the body; the slope of the wave bends it a little, so the shape lies under the water and not on it
			local on = clamp((Y[i] - s.y) / max(ey - Y[i], 1), 0, CLEARING.Slide)
			local x, z = X[i] + (X[i] - ex) * on - NX[i] * s.bend, Z[i] + (Z[i] - ez) * on - NZ[i] * s.bend
			local mx, mz = x - s.mx, z - s.mz
			if mx * mx + mz * mz < s.reach then
				local px, pz = x - s.x, z - s.z
				local u = clamp((px * s.dx + pz * s.dz) / s.long, 0, 1)
				local ax, az = px - s.dx * u, pz - s.dz * u
				local away, wide = sqrt(ax * ax + az * az), s.r + s.dr * u
				if s.light then
					local k = s.strength * closed * (1 - smooth(away / wide))
					lr, lg, lb = lr + s.colour[1] * k * (1 - lr), lg + s.colour[2] * k * (1 - lg), lb + s.colour[3] * k * (1 - lb)
				else
					local k = s.strength * (1 - smooth((away - wide + s.soft) / (2 * s.soft)))
					if k > dark then
						dark, body = k, s.colour
					end
				end
			end
		end
		-- the soft glows of a roof, where the line of sight thrown back by this slope passes them
		if glows[1] and m < FADE[2] then
			local facing = NX[i] * vx + NY[i] * vy + NZ[i] * vz
			local nx, ny, nz = NX[i] * ROUGH, NY[i], NZ[i] * ROUGH
			local turn = 2 * (nx * vx + ny * vy + nz * vz) / (nx * nx + ny * ny + nz * nz)
			local dx, dy, dz = turn * nx - vx, turn * ny - vy, turn * nz - vz
			local give = (GIVE[1] + (GIVE[2] - GIVE[1]) * (1 - clamp(facing, 0, 1)) ^ 2) * (1 - smooth((m - FADE[1]) / (FADE[2] - FADE[1]))) * (1 - F[i])
			local GAP, BARE, TALL = Config.Sheen.Gap, Config.Sheen.Bare, 1 - 1 / Config.Sheen.Tall ^ 2
			give *= BARE + (1 - BARE) * smooth(math.noise(X[i] / GAP[1], (Z[i] - t * GAP[3]) / GAP[2], 4.6) * 1.9 + 0.5)
			for _, s in glows[min(math.atan2(-vz, -vx) % (2 * math.pi) * SIDES // (2 * math.pi), SIDES - 1) + 1] do
				local px, py, pz = s.x - X[i], s.y - Y[i], s.z - Z[i]
				local along = px * dx + py * dy + pz * dz
				local off = py - dy * along -- it misses by this much in height, which counts less: so the glow is drawn out towards the eye
				local near = 1 - (px * px + py * py + pz * pz - along * along - off * off * TALL) / (s.wide * s.wide)
				if near > 0 and along > 0 then
					local k = give * near * near
					k /= 1 + k
					lr, lg, lb = lr + s.r * k * (1 - lr), lg + s.g * k * (1 - lg), lb + s.b * k * (1 - lb)
				end
			end
		end
		if body then
			-- a dark body also darkens the clear water above it, before it can be seen itself
			local k = dark * max(closed, CLEARING.Gloom * (1 - F[i]))
			-- it keeps the bright haze out of the water above it, so there the eye looks deeper and finds the creature itself
			if a < 1 then
				a = min(a, a + (CLEARING.Through - a) * smooth(dark * 2.5) * (1 - F[i]) * (1 - by))
			end
			-- never black: the light of the waves keeps running over it
			local own, tint = CLEARING.Veil[1] - 1, CLEARING.Veil[2]
			r, g, b = r + (r * own + body[1] * tint) * k, g + (g * own + body[2] * tint) * k, b + (b * own + body[3] * tint) * k
		end
		r, g, b = r + lr * (1 - r), g + lg * (1 - g), b + lb * (1 - b)
		-- mixed so that clear water over the empty deep looks just as it was painted; over a near floor the floor itself is the colour
		if a < 1 then
			a = max(a, min(closedFor(r, g, b, under), CLEARING.Shine)) -- a shine is a soft patch without edges: it hides what it comes from
			local left, own = (1 - a) * (1 - shelf[i]), (1 - a) * shelf[i]
			r, g, b = max(r * (1 - own) - left * under[1], 0) / a, max(g * (1 - own) - left * under[2], 0) / a, max(b * (1 - own) - left * under[3], 0) / a
			local top = max(r, g, b, 1) -- too bright: all three give way together, or the hue would turn
			r, g, b = r / top, g / top, b / top
		end
		r, g, b = r * kr, g * kg, b * kb
		if ash > 0 then
			local mean = (r + g + b) / 3
			r, g, b = r + (mean - r) * ash, g + (mean - g) * ash, b + (mean - b) * ash
		end
		if shine then
			-- firelight falls on the water's own colour, washed out: red on blue would stay black. What it adds closes the clear water just enough to carry it
			local water, lace = shine(X[i], Y[i], Z[i], NX[i], NY[i], NZ[i])
			flare[i] = lace
			if water > 0 then
				local grey = (WR[i] + WG[i] + WB[i]) / 3
				local L, own = FIRE.Light, 1 - FIRE.Pale
				local fr = L[1] * water * ((grey + (WR[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local fg = L[2] * water * ((grey + (WG[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local fb = L[3] * water * ((grey + (WB[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local shown = max(a, min(max(fr, fg, fb), 1))
				r, g, b, a = min((r * a + fr) / shown, 1), min((g * a + fg) / shown, 1), min((b * a + fb) / shown, 1), shown
			end
		end
		local warm = 0
		for _, l in lanterns do
			local lx, ly, lz = l.x - X[i], l.y - Y[i], l.z - Z[i]
			local d = sqrt(lx * lx + ly * ly + lz * lz) + 1e-6
			if d < LAMP.Reach then
				warm += (1 - d / LAMP.Reach) ^ 2 * max((NX[i] * lx + NY[i] * ly + NZ[i] * lz) / d, 0) * black
			end
		end
		gleam[i] = warm * LAMP.Foam
		if warm > 0 then
			local L, k = LAMP.Light, warm * LAMP.Water
			local shown = max(a, min(L[1] * k, 1))
			r, g, b, a = min((r * a + L[1] * k) / shown, 1), min((g * a + L[2] * k) / shown, 1), min((b * a + L[3] * k) / shown, 1), shown
		end
		alpha[i], R[i], G[i], B[i] = a, r, g, b
	end
end

return SeaSurface
