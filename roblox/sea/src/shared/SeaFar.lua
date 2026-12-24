--!strict
--!native
-- Purpose: the flat sea beyond the waves: which big still pieces lie where, how low and in what colour. Pure numbers.
-- Dependencies: Sea, SeaField, SeaConfig.Look.
-- Public: tiles(tones) -> { Tile }, level(tile, t) -> y of its top, under(tile, cx, cz) -> boolean, skirt() -> { { x, z } }, tile(x, z, tones) -> Tile?

local here = script.Parent :: any
local Config = require(here.SeaConfig)
local Sea = require(here.Sea)
local Field = require(here.SeaField)

local SeaFar = {}
local LOOK = Config.Look
local SIZE, HALF = LOOK.Tile, LOOK.Tile / 2
local SHARES = { -0.5, -0.25, 0, 0.25, 0.5 }

export type Tile = { x: number, z: number, r: number, g: number, b: number, spots: { { number } } }
type Tones = { [string]: { deep: { number }, mid: { number }, shallow: { number } } } -- r, g, b in 0..1

local function between(v: number, range: { number }): number
	v = math.clamp((v - range[1]) / (range[2] - range[1]), 0, 1)
	return v * v * (3 - 2 * v)
end

local weights = table.create(#Config.Regions, 0)

-- One piece with its middle at x, z; nil where it would lie wholly under land or in the Sunless Sea.
function SeaFar.tile(x: number, z: number, tones: Tones): Tile?
	local spots: { { number } } = {}
	local mixed, sum = { 0, 0, 0 }, 0
	for _, i in SHARES do
		for _, j in SHARES do
			local px, pz = x + i * SIZE, z + j * SIZE
			if Field.shore(px, pz) > 0 then
				Field.weights(px, pz, weights)
				if weights[Field.Index.sunless] < 0.5 then
					table.insert(spots, { px, pz })
					-- the same turn from pale to dark as in the waves
					local depth = -Field.bed(px, pz)
					local clear, pale = 1 - between(depth, LOOK.Clear), 1 - between(depth, LOOK.Pale)
					for n, region in Config.Regions do
						local w, tone = weights[n], tones[region.id]
						sum += w
						for c = 1, 3 do
							local v = tone.deep[c] + (tone.mid[c] - tone.deep[c]) * clear
							mixed[c] += (v + (tone.shallow[c] - v) * pale) * w
						end
					end
				end
			end
		end
	end
	if #spots == 0 then
		return nil
	end
	local tone = LOOK.StrokeTone / sum
	return { x = x, z = z, r = mixed[1] * tone, g = mixed[2] * tone, b = mixed[3] * tone, spots = spots }
end

-- The whole world's far sea, fixed in place.
function SeaFar.tiles(tones: Tones): { Tile }
	local out: { Tile } = {}
	for ix = -LOOK.Far, LOOK.Far - 1 do
		for iz = -LOOK.Far, LOOK.Far - 1 do
			local tile = SeaFar.tile((ix + 0.5) * SIZE, (iz + 0.5) * SIZE, tones)
			if tile then
				table.insert(out, tile)
			end
		end
	end
	return out
end

-- Its lowest still water: harbours and river mouths that hold their water must not lift the piece above the open sea.
function SeaFar.level(tile: Tile, t: number): number
	local y = math.huge
	for _, s in tile.spots do
		y = math.min(y, Sea.level(s[1], s[2], t))
	end
	return y - LOOK.FarLow
end

-- True where the piece would lie under the waves around cx, cz and could show in a trough.
function SeaFar.under(tile: { x: number, z: number }, cx: number, cz: number): boolean
	local near = LOOK.Reach + HALF
	return math.abs(tile.x - cx) < near and math.abs(tile.z - cz) < near
end

-- The pieces that travel with the waves and close the gap to the fixed ones, from the middle of the waves.
function SeaFar.skirt(): { { number } }
	local out: { { number } } = {}
	for ix = -2, 1 do
		for iz = -2, 1 do
			if ix < -1 or ix > 0 or iz < -1 or iz > 0 then
				table.insert(out, { (ix + 0.5) * SIZE, (iz + 0.5) * SIZE })
			end
		end
	end
	return out
end

return SeaFar
