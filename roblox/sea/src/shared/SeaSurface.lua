--!strict
--!native
-- Purpose: the drawn water as plain numbers: a grid that follows the camera, fine near it and coarse far out.
-- Dependencies: Sea, SeaField, SeaConfig (no instances: SeaClient puts the numbers into meshes, the offline film draws them).
-- Public: new(layout, palette) -> surface; surface:follow(x, z), :update(t, ring, ring), :move and :slope(corner, corner).

local here = script.Parent :: any
local Config = require(here.SeaConfig)
local Sea = require(here.Sea)
local Field = require(here.SeaField)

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

function SeaSurface.new(layout: Layout, palette: Palette)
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
		for iz = -half, half do
			for ix = -half, half do
				if l == 1 or math.abs(ix) > half / 2 or math.abs(iz) > half / 2 then
					local x, z = ix * c, iz * c
					gx[#gx + 1], gz[#gz + 1], level[#level + 1] = x, z, l
					index[key(x, z)] = #gx
				end
			end
		end
	end
	first[levels + 1] = #gx + 1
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
	for l = 1, levels do
		local c = cell * 2 ^ (l - 1)
		local half = n / 2
		local inner = if l == 1 then -1 else half / 2
		for iz = -half, half - 1 do
			for ix = -half, half - 1 do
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
	local tones = {}
	for i, region in Config.Regions do
		tones[i] = palette[region.id] or palette.orchard
	end
	local function zeros(): { number }
		return table.create(count, 0)
	end
	return setmetatable({
		count = count, tris = tris, first = first, levels = levels, level = level, cell = cell,
		reach = n / 2 * cell * 2 ^ (levels - 1), -- half the width of the whole grid
		step = cell * 8, -- the grid jumps this far, so near corners always stand on the same spots of the sea
		cx = 0, cz = 0, gx = gx, gz = gz, east = east, west = west, south = south, north = north,
		ships = nil :: { any }?, -- set by the client: { x, z, yaw, speed, length, beam, slam } per ship near by
		ground = nil :: ((number, number) -> number?)?, -- set by the client: height of the true ground at x, z
		places = table.create(count) :: { any }, looks = table.create(count) :: { any }, known = {} :: { [number]: any },
		ids = table.create(count, 0), edge = edge, tones = tones, palette = palette,
		x = zeros(), y = zeros(), z = zeros(), nx = zeros(), ny = table.create(count, 1), nz = zeros(),
		r = zeros(), g = zeros(), b = zeros(), foam = zeros(), light = zeros(),
	}, SeaSurface)
end

-- Moves the grid under the camera. Returns true when it jumped (the caller then moves its parts as well).
function SeaSurface.follow(self: any, x: number, z: number): boolean
	local cx, cz = floor(x / self.step + 0.5) * self.step, floor(z / self.step + 0.5) * self.step
	if cx == self.cx and cz == self.cz and self.places[1] then
		return false
	end
	self.cx, self.cz = cx, cz
	local old, kept = self.known, {}
	for i = 1, self.count do
		local px, pz = cx + self.gx[i], cz + self.gz[i]
		local id = floor(px / self.cell + 1e6 + 0.5) * 4e6 + floor(pz / self.cell + 1e6 + 0.5)
		self.ids[i] = id
		local spot = old[id]
		if not spot or (self.ground and not spot[3] and self.level[i] <= 2) then
			local place = Sea.place(px, pz)
			local look = table.create(12, 0)
			for r, tone in self.tones do
				local w = place.weights[r]
				if w > 0.004 then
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
				local n = math.noise(px / 210, pz / 210, 3.7) + 0.45 * math.noise(px / 74, pz / 74, 9.1)
				local bank, coral = smooth((n - 0.05) / 0.25) * reef * 0.85, smooth((-0.04 - n) / 0.14) * reef * 0.9
				for c = 1, 3 do
					local pale, dark = look[c + 6], self.palette.coral[c]
					look[c] += (pale - look[c]) * bank + (dark - look[c]) * coral
					look[c + 3] += (pale - look[c + 3]) * bank + (dark - look[c + 3]) * coral
				end
			end
			-- near the camera the true ground (if the caller can read it) decides where the edge of the water lies
			local ground: any = self.ground
			if ground ~= nil and self.level[i] <= 2 and math.abs(place.shore) < 700 then
				place.bed = ground(px, pz) or place.bed
			end
			spot = { place, look, self.level[i] <= 2 }
		end
		kept[id] = spot
		self.places[i], self.looks[i] = spot[1], spot[2]
	end
	self.known = kept
	return true
end

-- White water a ship leaves: a collar round the hull and two arms that open behind her. ships = the sailing client's list.
local WAKE = Config.Wake
local function wakeAt(ships: { any }, x: number, z: number): number
	local foam = 0
	for _, ship in ships do
		local dx, dz = x - ship.x, z - ship.z
		local reach = ship.length + ship.speed * WAKE.Seconds
		if dx * dx + dz * dz < reach * reach then
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local ahead, side = dx * ax + dz * az, math.abs(dx * az - dz * ax)
			local go = min(ship.speed / WAKE.Full, 1)
			local e = sqrt((ahead / (ship.length * 0.54)) ^ 2 + (side / (ship.beam * 0.75)) ^ 2)
			foam = max(foam, (1 - smooth(math.abs(e - 1) / 0.45)) * (0.55 + 0.4 * max(go, ship.slam or 0)))
			local behind = -ahead + ship.length * 0.35
			if behind > 0 then
				local arm = ship.beam * 0.45 + behind * WAKE.Open
				local gone = behind / (ship.speed * WAKE.Seconds + 1)
				local age = 1 - smooth(gone)
				local ridge = 1 - smooth(math.abs(side - arm) / (ship.beam * 0.35 + behind * 0.05))
				local churn = (1 - smooth(side / arm)) * 0.6
				-- it opens in holes, wider with age, so the water shows through; the churned middle goes first
				local whole = smooth(math.noise(x / WAKE.Hole, z / WAKE.Hole, 5.3) * 1.5 + 1.2 - WAKE.Bite * gone)
				foam = max(foam, go * age * whole * max(ridge, churn * (0.4 + 0.6 * age)))
			end
		end
	end
	return min(foam, 0.95)
end

local GREAT = Config.Great.Height
local PALE, PALE_W = Config.Look.Pale[1], Config.Look.Pale[2] - Config.Look.Pale[1]
local CLEAR, CLEAR_W = Config.Look.Clear[1], Config.Look.Clear[2] - Config.Look.Clear[1]
local LAND, CAPS, SUNK = Config.Shore.LandSink, Config.Shore.CapFold, Config.Shore.Sunk
local SUNLESS = Field.Index.sunless
-- Works out the rings from..to (1 = finest) for server time t: positions, slopes, colours and white water.
function SeaSurface.update(self: any, t: number, from: number, to: number)
	self:move(t, self.first[from], self.first[to + 1] - 1)
	self:slope(self.first[from], self.first[to + 1] - 1)
end

-- Corners a..z1 only, so that a caller can spread one ring over several frames.
function SeaSurface.move(self: any, t: number, a: number, z1: number)
	local X, Y, Z = self.x, self.y, self.z
	local cx, cz, gx, gz = self.cx, self.cz, self.gx, self.gz
	local R, G, B, F, M = self.r, self.g, self.b, self.foam, self.light
	local places, looks = self.places, self.looks
	local foamTone, sandTone, lightTone = self.palette.foam, self.palette.sand, self.palette.light
	local edge, ships = self.edge, self.ships
	for i = a, z1 do
		local place = places[i]
		local x, z = cx + gx[i], cz + gz[i]
		if place.shore < -LAND or place.weights[SUNLESS] > 0.5 then
			X[i], Y[i], Z[i], F[i], M[i] = x, SUNK, z, 0, 0 -- under the land nobody sees it; the Sunless Sea keeps its own water
		else
			local minL = self.cell * 2 ^ (self.level[i] - 1) * 2.5
			local y, ox, oz, foam, depth, fold, lift, still = Sea.surface(place, x, z, t, minL)
			if ships and self.level[i] <= 3 then
				foam = max(foam, wakeAt(ships, x, z))
			end
			local rim = edge[i]
			if rim < 1 then
				ox *= rim
				oz *= rim
				y = place.bed + still + (y - place.bed - still) * rim
				foam *= rim
			end
			X[i], Y[i], Z[i] = x + ox, y, z + oz
			local look = looks[i]
			-- shallow water is pale, the shelf is clear, the deep is dark
			local thick = still + max(lift, 0) * 5 -- a tall wave is dark, however thin the water it stands in
			local s1 = 1 - smooth((thick - PALE) / PALE_W)
			local s2 = 1 - smooth((thick - CLEAR) / CLEAR_W)
			local wet = 1 - smooth(depth / 3.2)
			local gloom = 1 - 0.55 * smooth(lift / (GREAT * 0.55)) -- the great wave comes in dark
			-- light shines through the top of a wave
			local glow = min(smooth((fold - 0.12) / 0.6) * 0.55 + smooth((lift - GREAT * 0.7) / (GREAT * 0.35)) * 0.5, 0.6)
			-- white water where the swell folds over, and a lace along the very edge
			foam = max(foam, smooth((fold - CAPS) / 0.3) * 0.9)
			if depth < 3 and depth > -1.5 then
				foam = max(foam, 0.75 * (1 - math.abs(depth - 0.6) / 2.4))
			end
			-- her mercy: where the sea lays itself down, a pale light runs along its edge
			local mercy = Sea.mercy(place, x, z, t) * (1 - smooth(math.abs(depth - 0.8) / 2.6))
			for c = 1, 3 do
				local v = look[c] + (look[c + 3] - look[c]) * s2
				v = (v + (look[c + 6] - v) * s1) * gloom
				v += (look[c + 9] - v) * glow
				v += (sandTone[c] - v) * wet * 0.75
				v += (foamTone[c] - v) * foam * 0.35
				v += (lightTone[c] - v) * mercy * 0.9
				if c == 1 then R[i] = v elseif c == 2 then G[i] = v else B[i] = v end
			end
			F[i], M[i] = max(foam, mercy * 0.8), mercy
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
end

return SeaSurface
