--!strict
--!optimize 2
--!native
-- Purpose: seabed height, distance to the shore and region weights for any place, from baked grids.
-- Dependencies: SeaConfig, SeaBedData, SeaShoreData.
-- Public: bed(x,z), shore(x,z) -> distance, seawardX, seawardZ, weights(x,z,out), region(x,z), deepness(x,z), hold(x,z), mouth(x,z) -> rise, river colour, Index; below(own) -> the same for a sea under the ground.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local BedData = require(here:WaitForChild("SeaBedData"))
local ShoreData = require(here:WaitForChild("SeaShoreData"))

local SeaField = {}

local floor, sqrt, exp, clamp, huge, max, min = math.floor, math.sqrt, math.exp, math.clamp, math.huge, math.max, math.min
local abs = math.abs
local INLETS = Config.Inlets
local REGIONS = Config.Regions
local COUNT = #REGIONS

local DIGIT = buffer.create(256)
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		buffer.writeu8(DIGIT, string.byte(alphabet, i), i - 1)
	end
end

local function decode(data: any, chars: number, value: (number) -> number): buffer
	local text = buffer.fromstring((string.gsub(data.Text, "%s", "")))
	local n = data.Width * data.Height
	local out = buffer.create(n * 4)
	for i = 0, n - 1 do
		local v = 0
		for c = 0, chars - 1 do
			v = v * 64 + buffer.readu8(DIGIT, buffer.readu8(text, i * chars + c))
		end
		buffer.writef32(out, i * 4, value(v))
	end
	return out
end

local bedGrid = decode(BedData, 1, function(v)
	return 24 - (v / 63) ^ 2 * 344
end)
local shoreGrid = decode(ShoreData, 2, function(v)
	return v * 2 - 400
end)
local BW, BH, BC, BX, BZ = BedData.Width, BedData.Height, BedData.Cell, BedData.X0, BedData.Z0
local SW, SH, SC, SX, SZ = ShoreData.Width, ShoreData.Height, ShoreData.Cell, ShoreData.X0, ShoreData.Z0

-- Height of the seabed at a place (coarse: 100 studs; the server's raycasts have the last word for footing).
function SeaField.bed(x: number, z: number): number
	local fx, fz = (x - BX) / BC - 0.5, (z - BZ) / BC - 0.5
	if fx < 0 or fz < 0 or fx >= BW - 1 or fz >= BH - 1 then
		return -320
	end
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local at = (iz * BW + ix) * 4
	local a, b = buffer.readf32(bedGrid, at), buffer.readf32(bedGrid, at + 4)
	local c, d = buffer.readf32(bedGrid, at + BW * 4), buffer.readf32(bedGrid, at + BW * 4 + 4)
	local top = a + (b - a) * fx
	return top + (c + (d - c) * fx - top) * fz
end

-- Studs to the nearest shore (sea positive, land negative) and the direction that leads out to sea.
function SeaField.shore(x: number, z: number): (number, number, number)
	local cx = clamp(x, SX + SC, SX + SC * (SW - 1))
	local cz = clamp(z, SZ + SC, SZ + SC * (SH - 1))
	local fx, fz = (cx - SX) / SC - 0.5, (cz - SZ) / SC - 0.5
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local at = (iz * SW + ix) * 4
	local a, b = buffer.readf32(shoreGrid, at), buffer.readf32(shoreGrid, at + 4)
	local c, d = buffer.readf32(shoreGrid, at + SW * 4), buffer.readf32(shoreGrid, at + SW * 4 + 4)
	local top, low = a + (b - a) * fx, c + (d - c) * fx
	local gx = (b - a) + ((d - c) - (b - a)) * fz
	local gz = low - top
	local g = sqrt(gx * gx + gz * gz)
	if g > 1e-3 then
		gx /= g
		gz /= g
	else
		gx, gz = -1, 0
	end
	local far = sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
	local off = top + (low - top) * fz + far
	for _, b in INLETS do -- harbour basins too small for the grid
		off = max(off, min(x - b.x0, b.x1 - x, z - b.z0, b.z1 - z))
	end
	return off, gx, gz
end

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local INDEX: { [string]: number } = {}
for i, r in REGIONS do
	INDEX[r.id] = i
end
SeaField.Index = INDEX

-- Region weights at a place, worked out from the seeds (slow; only for the cached corners).
local function measure(x: number, z: number, out: { number })
	local s = Config.Sunless
	local r = sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2)
	local ring = 1 - smooth((r - s.rim) / 500)
	local sunless = 1 - smooth((r - s.inner) / (s.outer - s.inner))
	local east = smooth((x - s.eastFrom) / 1500 + 0.5)
	local best = huge
	for i, region in REGIONS do
		local near = huge
		for _, seed in region.seeds do
			near = math.min(near, sqrt((x - seed[1]) ^ 2 + (z - seed[2]) ^ 2))
		end
		out[i] = near
		best = math.min(best, near)
	end
	local sum = 0
	for i = 1, COUNT do
		out[i] = if out[i] == huge then 0 else exp(-((out[i] - best) / Config.RegionBlend) ^ 2 * 3)
		sum += out[i]
	end
	for i = 1, COUNT do
		out[i] *= (1 - ring) / sum
	end
	out[INDEX.sunless] += ring * sunless
	out[INDEX.reefs] += ring * (1 - sunless) * east
	out[INDEX.cradle] += ring * (1 - sunless) * (1 - east)
end

local CELL, HALF = Config.RegionCell, Config.RegionHalf
local RN = floor(2 * HALF / CELL) + 2
local corners = buffer.create(RN * RN * COUNT * 4)
local known = buffer.create(RN * RN)
local scratch = table.create(COUNT, 0)

local function corner(ix: number, iz: number): number
	local n = iz * RN + ix
	if buffer.readu8(known, n) == 0 then
		buffer.writeu8(known, n, 1)
		measure(ix * CELL - HALF, iz * CELL - HALF, scratch)
		for i = 1, COUNT do
			buffer.writef32(corners, (n * COUNT + i - 1) * 4, scratch[i])
		end
	end
	return n * COUNT * 4
end

-- How enclosed a place is by the Fishing Bay's shores, 0 or 1 with a soft edge.
local function bayShare(x: number, z: number): number
	local b = Config.Bay
	if x < b.x0 or x > b.x1 or z < b.z0 or z > b.z1 then
		return 0
	end
	local south = b.z1 - math.max(0, x - b.bendX) * b.bend
	return smooth(math.min(x - b.x0, b.x1 - x, z - b.z0, south - z) / b.fade)
end

-- Fills out[1..#Regions] with the share each region has here (they add up to 1).
function SeaField.weights(x: number, z: number, out: { number })
	local fx = clamp((x + HALF) / CELL, 0, RN - 1.001)
	local fz = clamp((z + HALF) / CELL, 0, RN - 1.001)
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local a, b, c, d = corner(ix, iz), corner(ix + 1, iz), corner(ix, iz + 1), corner(ix + 1, iz + 1)
	local wa, wb, wc, wd = (1 - fx) * (1 - fz), fx * (1 - fz), (1 - fx) * fz, fx * fz
	local bay = bayShare(x, z)
	for i = 0, COUNT - 1 do
		local o = i * 4
		out[i + 1] = (buffer.readf32(corners, a + o) * wa + buffer.readf32(corners, b + o) * wb
			+ buffer.readf32(corners, c + o) * wc + buffer.readf32(corners, d + o) * wd) * (1 - bay)
	end
	out[INDEX.bay] += bay
end

local pick = table.create(COUNT, 0)
-- The region that rules a place: its id and its index in SeaConfig.Regions.
function SeaField.region(x: number, z: number): (string, number)
	SeaField.weights(x, z, pick)
	local best = 1
	for i = 2, COUNT do
		if pick[i] > pick[best] then
			best = i
		end
	end
	return REGIONS[best].id, best
end

-- 0 on the shelf, in the Cradle, the Bay and the Sunless Sea; 1 in her open ocean.
function SeaField.deepness(x: number, z: number): number
	local id = SeaField.region(x, z)
	if id == "bay" or id == "cradle" or id == "sunless" then
		return 0
	end
	local from, to = Config.Deep.From, Config.Deep.To
	return smooth((SeaField.shore(x, z) - from) / (to - from))
end

-- Share of the tide a place gets (1 = all of it, 0 = held still: river mouths, paid harbours).
function SeaField.hold(x: number, z: number): number
	local share = 1
	for _, h in Config.Holds do
		local dx, dz = x - h.x, z - h.z
		local r2 = dx * dx + dz * dz
		if r2 < h.r1 * h.r1 then
			share *= h.keep + (1 - h.keep) * smooth((sqrt(r2) - h.r0) / (h.r1 - h.r0))
		end
	end
	return share
end

-- How many studs the sea rises to meet a river that ends above it, and how much of the river's colour it has there, 0 to 1.
function SeaField.mouth(x: number, z: number): (number, number)
	for _, m in Config.Mouths do
		local dx, dz = x - m.x, z - m.z
		local reach = max(m.To, m.Run)
		if dx * dx + dz * dz < reach * reach then
			local up, side = dx * m.ux + dz * m.uz, abs(dx * m.uz - dz * m.ux)
			local near = 1 - smooth((max(side, up) - m.From) / (m.To - m.From))
			local rise = if up > 0 then min(m.High + up * m.Up, m.Top) else m.High * smooth(1 + up / m.Run)
			return rise * near, smooth(1 + min(up, 0) / m.Stain) * near
		end
	end
	return 0, 0
end

-- A sea under the ground has no map of its own: open water of one region, shallower and quieter round its islands (SeaConfig.Below). The drawn edge comes from rays at the camera.
function SeaField.below(own: any): any
	local Under, NEAR = {}, Config.Below.Near
	local mine = INDEX[own.id]
	-- studs from the nearest island's middle beyond its shelf, 0 on it
	local function away(x: number, z: number): number
		local best = huge
		for _, isle in own.isles do
			local dx, dz = x - isle[1], z - isle[2]
			best = min(best, sqrt(dx * dx + dz * dz) - isle[3])
		end
		return max(best, 0)
	end
	Under.Index = INDEX
	function Under.bed(x: number, z: number): number
		return own.base - NEAR.Bed - (NEAR.Deep - NEAR.Bed) * smooth(away(x, z) / NEAR.Slope)
	end
	function Under.shore(x: number, z: number): (number, number, number)
		return NEAR.Shore + away(x, z), 0, 1
	end
	function Under.weights(_x: number, _z: number, out: { number })
		for i = 1, COUNT do
			out[i] = if i == mine then 1 else 0
		end
	end
	function Under.region(_x: number, _z: number): (string, number)
		return own.id, mine
	end
	function Under.deepness(_x: number, _z: number): number
		return 0
	end
	function Under.mouth(_x: number, _z: number): (number, number)
		return 0, 0
	end
	function Under.hold(_x: number, _z: number): number
		return 1
	end
	return Under
end

return SeaField
